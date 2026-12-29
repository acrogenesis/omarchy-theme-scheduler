#!/usr/bin/env bash

# Apply the palette before listing backgrounds so stock/user overlays are
# resolved by Omarchy, exactly as they are for a manual theme change.
theme=${1:?A theme is required}
random_background=${2:-false}

# Bound the error stream collected by the shell. Drain the remainder so a
# verbose theme hook still finishes and returns its original exit status.
exec 2> >(head -c 4096 >&2; cat >/dev/null)

if [[ $random_background != true ]]; then
  exec omarchy theme set "$theme"
fi

current_dir="$HOME/.local/state/omarchy/current"
slug=$(printf '%s' "$theme" | tr '[:upper:]' '[:lower:]' | tr ' ' '-')
active_theme() {
  [[ -f $current_dir/theme.name ]] && head -c 1024 -- "$current_dir/theme.name" 2>/dev/null
}
current_theme=$(active_theme)

# Reapplying a fixed theme should still shuffle its wallpaper without
# rebuilding the palette or restarting themed applications.
if [[ $current_theme != "$slug" ]]; then
  # Theme hooks can move staged images into a different gallery. Wait for
  # them before listing candidates, without flashing the primary wallpaper.
  OMARCHY_THEME_SKIP_BACKGROUND=1 OMARCHY_THEME_WAIT=1 omarchy theme set "$theme" || exit $?
fi

# A manual theme change may have happened while the theme command ran.
if [[ $(active_theme) != "$slug" ]]; then
  echo "The active theme changed before its background could be selected." >&2
  exit 1
fi

# Reservoir sampling keeps a single candidate regardless of gallery size.
# Only exclude the current file when staying on the same theme. A palette
# change can put a different image at the same staged path.
chosen=''
fallback=''
count=0
while IFS= read -r -d '' background; do
  if [[ $current_theme == "$slug" && $background -ef $current_dir/background ]]; then
    fallback=$background
    continue
  fi
  (( ++count ))
  if (( SRANDOM % count == 0 )); then
    chosen=$background
  fi
done < <(
  find -L "$HOME/.config/omarchy/backgrounds/$slug/" "$current_dir/theme/backgrounds/" \
    -maxdepth 1 -type f ! -name '*@*' \
    \( -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.png' -o -iname '*.gif' -o -iname '*.bmp' -o -iname '*.webp' \) \
    -print0 2>/dev/null
)

# A single-image theme reuses its wallpaper. A theme with none still
# succeeds. Recheck after the scan in case a manual switch intervened.
chosen=${chosen:-$fallback}
[[ -n $chosen ]] || exit 0
if [[ $(active_theme) != "$slug" ]]; then
  echo "The active theme changed during wallpaper selection." >&2
  exit 1
fi
exec omarchy theme bg set "$chosen"
