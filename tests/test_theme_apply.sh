#!/usr/bin/env bash
set -euo pipefail

script="$(cd "$(dirname "$0")/.." && pwd)/ThemeApply.sh"
test_root=$(mktemp -d)
trap 'rm -rf "$test_root"' EXIT

export HOME="$test_root/home with spaces"
export TEST_ROOT="$test_root"
export PATH="$test_root/bin:$PATH"
current="$HOME/.local/state/omarchy/current"
extras="$HOME/.config/omarchy/backgrounds/test-theme"
mkdir -p "$test_root/bin" "$test_root/fixtures/test-theme/backgrounds" "$current"

# Exercise the helper's actual dispatch, staging and symlink handling without
# changing the desktop. Deterministic shuffling lets every variant be tested.
cat >"$test_root/bin/omarchy" <<'MOCK'
#!/usr/bin/env bash
set -euo pipefail
current="$HOME/.local/state/omarchy/current"
if [[ $1 == theme && $2 == set && $# == 3 ]]; then
  printf '%s' "$3" >"$TEST_ROOT/applied-theme"
  printf '%s' "${OMARCHY_THEME_SKIP_BACKGROUND:-}" >"$TEST_ROOT/skip-background"
  [[ ${APPLY_EXIT:-0} == 0 ]] || exit "$APPLY_EXIT"
  slug=$(printf '%s' "$3" | tr '[:upper:]' '[:lower:]' | tr ' ' '-')
  rm -rf "$current/theme"
  cp -a "$TEST_ROOT/fixtures/$slug" "$current/theme"
  printf '%s\n' "${CHANGED_THEME:-$slug}" >"$current/theme.name"
  # A noninteractive theme change returns before its hooks unless asked to wait.
  if [[ ${OMARCHY_THEME_WAIT:-} == 1 && -f "$current/theme/backgrounds/stock.webp" ]]; then
    mv "$current/theme/backgrounds/stock.webp" "$HOME/.config/omarchy/backgrounds/$slug/wide.webp"
  fi
elif [[ $1 == theme && $2 == bg && $3 == set && $# == 4 ]]; then
  printf '%s' "$4" >"$TEST_ROOT/applied-background"
  [[ ${BG_EXIT:-0} == 0 ]] || exit "$BG_EXIT"
  [[ -f $4 ]]
  ln -nsf "$(realpath "$4")" "$current/background"
else
  printf 'Unexpected call: %s\n' "$*" >&2
  exit 1
fi
MOCK

cat >"$test_root/bin/shuf" <<'MOCK'
#!/usr/bin/env bash
[[ $* == '-z -n 1' ]] || exit 1
mapfile -d '' -t entries
printf '%s\0' "${entries[@]}" >"$TEST_ROOT/pool"
printf '%s\0' "${entries[${SHUF_INDEX:-0}]}"
MOCK
chmod +x "$test_root/bin/omarchy" "$test_root/bin/shuf"

checks=0
equal() {
  checks=$((checks + 1))
  if [[ $2 != "$3" ]]; then
    printf 'FAIL %s\nexpected: %s\nactual: %s\n' "$1" "$3" "$2" >&2
    exit 1
  fi
}

reset_case() {
  rm -rf "$current" "$HOME/.config/omarchy/backgrounds" "$test_root/fixtures/test-theme"
  rm -f "$test_root/applied-theme" "$test_root/applied-background" "$test_root/skip-background" "$test_root/pool"
  mkdir -p "$current/theme/backgrounds" "$extras" "$test_root/fixtures/test-theme/backgrounds"
  printf 'other-theme\n' >"$current/theme.name"
  unset APPLY_EXIT BG_EXIT CHANGED_THEME SHUF_INDEX OMARCHY_THEME_WAIT
}

reset_case
bash "$script" "Test Theme"
equal 'default applies the configured theme' "$(cat "$test_root/applied-theme")" 'Test Theme'
equal 'default retains Omarchy background behavior' "$(cat "$test_root/skip-background")" ''
equal 'default does not shuffle' "$(test -f "$test_root/pool" && echo yes || echo no)" no

reset_case
touch "$test_root/fixtures/test-theme/backgrounds/stock.webp"
bash "$script" "Test Theme" true
equal 'random selection sees the wallpaper after the theme hook moves it' \
  "$(readlink "$current/background")" "$extras/wide.webp"

reset_case
touch "$test_root/fixtures/test-theme/backgrounds/1-primary.png" \
  "$test_root/fixtures/test-theme/backgrounds/2-variant.png"
touch "$current/theme/backgrounds/1-primary.png"
ln -s "$current/theme/backgrounds/1-primary.png" "$current/background"
export SHUF_INDEX=1
bash "$script" "Test Theme" true
equal 'new theme skips the primary wallpaper' "$(cat "$test_root/skip-background")" 1
mapfile -d '' -t pool <"$test_root/pool"
equal 'new theme keeps all variants despite reusing staged paths' "${#pool[@]}" 2
equal 'a secondary variant is selectable' "$(cat "$test_root/applied-background")" \
  "$current/theme/backgrounds/2-variant.png"

# The same fixed theme shuffles again and must exclude the active image.
rm "$test_root/applied-theme"
export SHUF_INDEX=0
bash "$script" "Test Theme" true
equal 'same theme does not rebuild its palette' "$(test -f "$test_root/applied-theme" && echo yes || echo no)" no
equal 'same theme avoids the active wallpaper' "$(cat "$test_root/applied-background")" \
  "$current/theme/backgrounds/1-primary.png"

reset_case
printf 'test-theme\n' >"$current/theme.name"
touch "$current/theme/backgrounds/1-primary.png" "$current/theme/backgrounds/2-variant.WEBP"
touch "$current/theme/backgrounds/ignored.txt" "$current/theme/backgrounds/2-variant@32x9.png"
mkdir "$current/theme/backgrounds/subdirectory"
touch "$current/theme/backgrounds/subdirectory/nested.png"
extra_image="$extras/extra image"$'\n''variant.jpg'
touch "$extra_image"
bash "$script" 'Test Theme' true
mapfile -d '' -t pool <"$test_root/pool"
equal 'includes user images and case-insensitive formats, excludes non-candidates' "${#pool[@]}" 3
equal 'spaces and newlines in paths survive' "$(cat "$test_root/applied-background")" "$extra_image"

# bg set canonicalizes paths; comparisons must recognize a symlinked source.
mv "$current/theme/backgrounds" "$test_root/linked backgrounds"
ln -s "$test_root/linked backgrounds" "$current/theme/backgrounds"
ln -nsf "$test_root/linked backgrounds/1-primary.png" "$current/background"
bash "$script" 'Test Theme' true
mapfile -d '' -t pool <"$test_root/pool"
equal 'active image excluded through symlinked paths' "${#pool[@]}" 2
equal 'remaining staged image stays available' "${pool[1]}" "$current/theme/backgrounds/2-variant.WEBP"

reset_case
printf 'test-theme\n' >"$current/theme.name"
touch "$current/theme/backgrounds/only.png"
ln -s "$current/theme/backgrounds/only.png" "$current/background"
bash "$script" 'Test Theme' true
equal 'single-background theme succeeds' "$(cat "$test_root/applied-background")" "$current/theme/backgrounds/only.png"

reset_case
bash "$script" 'Test Theme' true
equal 'theme without backgrounds still applies' "$(cat "$current/theme.name")" test-theme
equal 'theme without backgrounds skips bg set' "$(test -f "$test_root/applied-background" && echo yes || echo no)" no

reset_case
export APPLY_EXIT=23
status=0
bash "$script" 'Test Theme' true || status=$?
equal 'theme failures propagate' "$status" 23
equal 'failed theme never sets a background' "$(test -f "$test_root/applied-background" && echo yes || echo no)" no

reset_case
printf 'test-theme\n' >"$current/theme.name"
touch "$current/theme/backgrounds/image.png"
export BG_EXIT=24
status=0
bash "$script" 'Test Theme' true || status=$?
equal 'background failures propagate' "$status" 24

reset_case
touch "$test_root/fixtures/test-theme/backgrounds/image.png"
export CHANGED_THEME=manual-theme
status=0
bash "$script" 'Test Theme' true 2>"$test_root/error" || status=$?
equal 'manual theme change aborts wallpaper selection' "$status" 1
equal 'manual theme change does not set a wallpaper' "$(test -f "$test_root/applied-background" && echo yes || echo no)" no

printf 'ok - %s theme application checks\n' "$checks"
