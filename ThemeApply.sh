#!/usr/bin/env bash

# Apply the palette before listing backgrounds so stock/user overlays are
# resolved by Omarchy, exactly as they are for a manual theme change.
theme=${1:?A theme is required}
random_background=${2:-false}

if [[ $random_background != true ]]; then
  exec omarchy theme set "$theme"
fi

current_dir="$HOME/.local/state/omarchy/current"
slug=$(printf '%s' "$theme" | tr '[:upper:]' '[:lower:]' | tr ' ' '-')
current_theme=$(cat "$current_dir/theme.name" 2>/dev/null)

# Reapplying a fixed theme should still shuffle its wallpaper without
# rebuilding the palette or restarting themed applications.
if [[ $current_theme != "$slug" ]]; then
  # Theme hooks can move staged images into a different gallery. Wait for
  # them before listing candidates, without flashing the primary wallpaper.
  OMARCHY_THEME_SKIP_BACKGROUND=1 OMARCHY_THEME_WAIT=1 omarchy theme set "$theme" || exit $?
fi

# A manual theme change may have happened while the theme command ran.
if [[ $(cat "$current_dir/theme.name" 2>/dev/null) != "$slug" ]]; then
  echo "The active theme changed before its background could be selected." >&2
  exit 1
fi

mapfile -d '' -t backgrounds < <(
  find -L "$HOME/.config/omarchy/backgrounds/$slug/" "$current_dir/theme/backgrounds/" \
    -maxdepth 1 -type f ! -name '*@*' \
    \( -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.png' -o -iname '*.gif' -o -iname '*.bmp' -o -iname '*.webp' \) \
    -print0 2>/dev/null | sort -z
)

# Themes without wallpapers can still apply their palette successfully.
(( ${#backgrounds[@]} )) || exit 0

# Only exclude the active image when staying on the same theme. A theme
# change replaces the staged files, so the old link can now name a new image.
if [[ $current_theme == "$slug" ]]; then
  # bg set resolves symlinks; compare files rather than path strings.
  alternatives=()
  for background in "${backgrounds[@]}"; do
    [[ $background -ef $current_dir/background ]] || alternatives+=("$background")
  done
  if (( ${#alternatives[@]} )); then
    backgrounds=("${alternatives[@]}")
  fi
fi

mapfile -d '' -t chosen < <(printf '%s\0' "${backgrounds[@]}" | shuf -z -n 1)
exec omarchy theme bg set "${chosen[0]}"
