#!/usr/bin/env bash
set -euo pipefail

test_root=$(mktemp -d)
trap 'rm -rf "$test_root"' EXIT

export HOME="$test_root/home"
export OMARCHY_PATH="$test_root/omarchy"
script="$(dirname "$0")/../ThemeCatalog.sh"
mkdir -p "$HOME/.config/omarchy/themes/custom-no-mode" \
  "$HOME/.config/omarchy/themes/overlaid" \
  "$OMARCHY_PATH/themes/dark-stock" \
  "$OMARCHY_PATH/themes/light-stock" \
  "$OMARCHY_PATH/themes/overlaid"

printf 'mode = "dark"\n' >"$OMARCHY_PATH/themes/dark-stock/colors.toml"
printf 'mode = "light"\n' >"$OMARCHY_PATH/themes/light-stock/colors.toml"
printf 'mode = "dark"\n' >"$OMARCHY_PATH/themes/overlaid/colors.toml"
printf 'mode = "light"\n' >"$HOME/.config/omarchy/themes/overlaid/colors.toml"

expected=$'Custom No Mode\t\nDark Stock\tdark\nLight Stock\tlight\nOverlaid\tlight'
actual=$(bash "$script")

if [[ $actual != "$expected" ]]; then
  printf 'FAIL theme catalog\nexpected:\n%s\nactual:\n%s\n' "$expected" "$actual" >&2
  exit 1
fi

printf 'ok - theme catalog reads modes and respects user overlays\n'

themes="$HOME/.config/omarchy/themes"
mkdir -p "$themes/"$'invalid\nrow' "$themes/"$'invalid\tfield' "$themes/long-file" "$themes/pipe"
mkfifo "$themes/pipe/colors.toml"
printf '%65536s\nmode = "dark"\n' '' >"$themes/long-file/colors.toml"
actual=$(timeout 5 bash "$script")
[[ $actual != *Invalid* && $actual == *$'Long File\t\n'* && $actual == *$'Pipe\t' ]]

# Use only valid names for the count check. Directory traversal order
# varies across filesystems, and rejected names also consume a scan slot.
export HOME="$test_root/many"
mkdir -p "$HOME/.config/omarchy/themes"/item-{001..300}
timeout 15 bash "$script" >"$test_root/catalog"
rows=$(wc -l <"$test_root/catalog")
bytes=$(wc -c <"$test_root/catalog")
if (( rows != 256 || bytes > 256 * 262 )); then
  printf 'FAIL expected 256 bounded catalog rows, got %s rows and %s bytes\n' "$rows" "$bytes" >&2
  exit 1
fi
printf 'ok - theme catalog caps names, rows and metadata reads, skips non-files\n'
