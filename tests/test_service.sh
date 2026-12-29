#!/usr/bin/env bash
set -euo pipefail

# Run the real QML service with a temporary HOME and an Omarchy test double;
# this never sends theme or background commands to the running desktop.
command -v qs >/dev/null || { echo 'Quickshell (qs) is required for service integration tests.' >&2; exit 1; }
test_root=$(mktemp -d)
trap 'rm -rf "$test_root"' EXIT
script_dir=$(cd "$(dirname "$0")" && pwd)
repo_dir=$(cd "$script_dir/.." && pwd)
mkdir -p "$test_root/config/tests"
# Keep the production import paths inside Quickshell's test config root.
cp "$script_dir/test_service.qml" "$test_root/config/tests/TestService.qml"
printf 'import "tests" as Tests\nTests.TestService {}\n' >"$test_root/config/shell.qml"
cp "$repo_dir/Service.qml" "$repo_dir/Schedule.js" "$repo_dir/ThemeApply.sh" \
  "$repo_dir/ThemeCatalog.sh" "$repo_dir/ReadSmallFile.sh" "$test_root/config/"

export HOME="$test_root/home"
export OMARCHY_PATH="$test_root/omarchy"
export QT_QPA_PLATFORM=offscreen
export PATH="$test_root/bin:$PATH"
export SERVICE_TEST_ROOT="$test_root"
mkdir -p "$test_root/bin" "$HOME/.config/omarchy/theme-scheduler" \
  "$HOME/.local/state/omarchy/current/theme" "$HOME/.local/state/omarchy/settings" \
  "$OMARCHY_PATH/themes/test-random"
# Start before the timezone resolves. Either solar period should apply Test One
# once, with no intermediate switch based on the fixed fallback times.
cat >"$test_root/config/TimezoneLocation.sh" <<'MOCK'
sleep 0.3
printf 'Test/City\t+0000+00000\n'
MOCK
printf '{"enabled":true,"scheduleMode":"solar","dayTheme":"Test One","nightTheme":"Test One"}\n' \
  >"$HOME/.config/omarchy/theme-scheduler/config.json"
printf 'test-startup\n' >"$HOME/.local/state/omarchy/current/theme.name"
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

# Replace watched files as an external editor would. Whitespace padding
# keeps the oversized JSON valid, so accidental prefix parsing is visible.
cat >"$test_root/inputs" <<'MOCK'
#!/usr/bin/env bash
set -euo pipefail
config="$HOME/.config/omarchy/theme-scheduler/config.json"
weather="$HOME/.local/state/omarchy/settings/weather.json"
theme="$HOME/.local/state/omarchy/current/theme.name"
if [[ $1 == oversize ]]; then
  printf '%-16385s' '{"enabled":true}' >"$SERVICE_TEST_ROOT/oversize"
  cp "$SERVICE_TEST_ROOT/oversize" "$config.new"
  printf '%-16385s' '{"name":"Ignored","latitude":3,"longitude":4}' >"$weather.new"
  printf '%-1025s' 'ignored' >"$theme.new"
else
  cmp "$config" "$SERVICE_TEST_ROOT/oversize"
  printf '{"enabled":false,"dayTheme":"Recovered"}\n' >"$config.new"
  printf '{"name":"Recovered","latitude":3,"longitude":4}\n' >"$weather.new"
  printf 'recovered\n' >"$theme.new"
fi
mv "$config.new" "$config"
mv "$weather.new" "$weather"
mv "$theme.new" "$theme"
MOCK

if ! output=$(timeout 20 qs -p "$test_root/config/shell.qml" --no-color 2>&1); then
  printf '%s\n' "$output" >&2
  exit 1
fi
if [[ $output != *'ok - service integration:'* || $output == *'FAIL:'* ]]; then
  printf '%s\n' "$output" >&2
  exit 1
fi

expected=$'Test One\nTest Two\nTest Three\nTest Five\nTest Fail\nTest Recovery\nTest Night\nTest Random'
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

printf 'ok - service integration: solar startup, edits, queues, random wallpapers, oversized inputs and recovery\n'
