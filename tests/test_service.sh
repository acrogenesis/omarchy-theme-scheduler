#!/usr/bin/env bash
set -euo pipefail

# Run the real QML service with a temporary HOME and an Omarchy test double;
# this never sends theme or background commands to the running desktop.
command -v qs >/dev/null || { echo 'Quickshell (qs) is required for service integration tests.' >&2; exit 1; }
test_root=$(mktemp -d)
trap 'rm -rf "$test_root"' EXIT
script_dir=$(cd "$(dirname "$0")" && pwd)
repo_dir=$(cd "$script_dir/.." && pwd)
mkdir -p "$test_root/config"
cp "$script_dir/test_service.qml" "$test_root/config/shell.qml"
cp "$repo_dir/Service.qml" "$repo_dir/Schedule.js" "$repo_dir/ThemeApply.sh" \
  "$repo_dir/ThemeCatalog.sh" "$repo_dir/TimezoneLocation.sh" "$test_root/config/"

export HOME="$test_root/home"
export OMARCHY_PATH="$test_root/omarchy"
export QT_QPA_PLATFORM=offscreen
export PATH="$test_root/bin:$PATH"
export SERVICE_TEST_ROOT="$test_root"
mkdir -p "$test_root/bin" "$HOME/.config/omarchy/theme-scheduler" \
  "$HOME/.local/state/omarchy/current/theme" "$OMARCHY_PATH/themes/test-random"
printf '{"enabled":false,"dayTheme":"Test One","nightTheme":"Test Inactive"}\n' \
  >"$HOME/.config/omarchy/theme-scheduler/config.json"
printf 'test-one\n' >"$HOME/.local/state/omarchy/current/theme.name"
printf 'mode = "dark"\n' >"$OMARCHY_PATH/themes/test-random/colors.toml"

cat >"$test_root/bin/omarchy" <<'MOCK'
#!/usr/bin/env bash
set -euo pipefail
current="$HOME/.local/state/omarchy/current"
if [[ $1 == theme && $2 == set && $# == 3 ]]; then
  printf '%s\n' "$3" >>"$SERVICE_TEST_ROOT/themes"
  sleep 0.15
  [[ $3 != 'Test Fail' ]] || { echo 'Test theme failed' >&2; exit 23; }
  slug=$(printf '%s' "$3" | tr '[:upper:]' '[:lower:]' | tr ' ' '-')
  rm -rf "$current/theme"
  mkdir -p "$current/theme/backgrounds"
  touch "$current/theme/backgrounds/1-primary.png" "$current/theme/backgrounds/2-variant.png"
  printf '%s\n' "$slug" >"$current/theme.name"
elif [[ $1 == theme && $2 == bg && $3 == set && $# == 4 ]]; then
  printf '%s\n' "$4" >>"$SERVICE_TEST_ROOT/backgrounds"
  ln -nsf "$4" "$current/background"
else
  printf 'Unexpected call: %s\n' "$*" >&2
  exit 1
fi
MOCK
chmod +x "$test_root/bin/omarchy"

if ! output=$(timeout 20 qs -p "$test_root/config/shell.qml" --no-color 2>&1); then
  printf '%s\n' "$output" >&2
  exit 1
fi
if [[ $output != *'ok - service integration:'* || $output == *'FAIL:'* ]]; then
  printf '%s\n' "$output" >&2
  exit 1
fi

expected=$'Test Two\nTest Three\nTest Five\nTest Fail\nTest Recovery\nTest Night\nTest Random'
actual=$(cat "$test_root/themes")
if [[ $actual != "$expected" ]]; then
  printf 'FAIL service theme calls\nexpected:\n%s\nactual:\n%s\n' "$expected" "$actual" >&2
  exit 1
fi

mapfile -t backgrounds <"$test_root/backgrounds"
if [[ ${#backgrounds[@]} != 2 || ${backgrounds[0]} == "${backgrounds[1]}" ]]; then
  echo 'FAIL service must select two different wallpapers without rebuilding the same theme' >&2
  exit 1
fi

printf 'ok - service integration: active/inactive day and night edits, busy/failure queues, disabled state, random wallpapers\n'
