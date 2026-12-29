#!/usr/bin/env bash

# Omarchy's public theme list contains names only. Add the authoritative
# light/dark mode from each effective colors.toml for the scheduler.
omarchy_path="${OMARCHY_PATH:-/usr/share/omarchy}"
user_themes="$HOME/.config/omarchy/themes"

# Limit names before sorting or opening metadata. User themes come first.
# Keep NUL framing until control characters have been excluded from the TSV.
export LC_ALL=C
{
  find "$user_themes" -mindepth 1 -maxdepth 1 \( -type d -o -type l \) -printf '%f\0' 2>/dev/null
  find "$omarchy_path/themes" -mindepth 1 -maxdepth 1 -type d -printf '%f\0' 2>/dev/null
} | head -z -n 256 | sort -zu | while IFS= read -r -d '' slug; do
  [[ ${#slug} -le 255 && $slug != *[[:cntrl:]]* ]] || continue
  colors="$user_themes/$slug/colors.toml"
  [[ -f "$colors" ]] || colors="$omarchy_path/themes/$slug/colors.toml"

  mode=''
  if [[ -f "$colors" ]]; then
    mode=$(head -c 65536 -- "$colors" 2>/dev/null |
      sed -nE 's/^[[:space:]]*mode[[:space:]]*=[[:space:]]*"(dark|light)".*/\1/p' | head -n 1)
  fi
  name=$(sed -E 's/(^|-)([a-z])/\1\u\2/g; s/-/ /g' <<<"$slug")
  printf '%s\t%s\n' "$name" "$mode"
done
