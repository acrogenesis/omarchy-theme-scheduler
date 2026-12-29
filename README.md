# Theme Scheduler for Omarchy

Automatically switch between a light and dark Omarchy theme at sunrise and
sunset, or at times you set. The plugin runs inside Omarchy Shell, catches up
after sleep or restart, and does not require root access or systemd units.

![Theme Scheduler using Melbourne sunrise and sunset times, with wallpaper randomization enabled](preview.png)

## Features

- Independent day and night themes
- Sunrise/sunset scheduling, computed locally, from a location it works out for itself
- Random light and dark choices using each theme's Omarchy mode metadata
- Optional random wallpaper variants for both fixed and random theme choices
- 15-minute schedule controls
- Local-time operation with overnight schedules supported
- Resume/restart catch-up
- Manual theme overrides remain until the next scheduled boundary
- Bar panel, middle-click “apply now,” and shell IPC controls
- Configuration stored at `~/.config/omarchy/theme-scheduler/config.json`

## Install

```bash
omarchy plugin add https://github.com/acrogenesis/omarchy-theme-scheduler.git --enable
```

On first install, automatic switching is off. Choose the two themes and
times in the bar panel, then enable automatic switching.

## Upgrading from 0.4.0 or earlier

The marketplace retired `acrogenesis.theme-scheduler`. Version 0.5.0 uses
`io.github.acrogenesis.theme-scheduler`. A regular plugin update changes
the manifest but leaves the installation directory and bar entry under the
old ID. Migrate once, even if you already pulled the new version.

For a standard Git install, save any local code edits first. The remove
command deletes the plugin checkout. It leaves your schedule, selected themes,
wallpaper preference and automation setting in
`~/.config/omarchy/theme-scheduler/config.json`.

```bash
omarchy plugin remove acrogenesis.theme-scheduler
omarchy plugin add https://github.com/acrogenesis/omarchy-theme-scheduler.git --enable
omarchy-shell io.github.acrogenesis.theme-scheduler status
```

Choose the previous bar section during installation. Replace the old ID in
custom shortcuts and scripts. If you manage `shell.json` yourself, replace
the old widget ID in place. Keep only one scheduler enabled.

## Requirements

- Omarchy 4 with the Quattro shell plugin API
- Bash 5.1 or later, GNU coreutils, findutils, sed, awk and tzdata, included in Omarchy
- No extra packages, root access or network service required

## Remove

```bash
omarchy plugin remove io.github.acrogenesis.theme-scheduler
```

Removing the plugin leaves its settings at
`~/.config/omarchy/theme-scheduler/config.json` so a later reinstall can reuse
them. Delete that file separately only if you also want to discard the saved
schedule and theme choices.

## Local checkout

For a development install, link the checkout instead of installing a second
copy. When migrating an existing development link, unlink the old ID first.

```bash
ln -s "$PWD" ~/.config/omarchy/plugins/io.github.acrogenesis.theme-scheduler
omarchy-shell shell rescanPlugins
omarchy plugin enable io.github.acrogenesis.theme-scheduler --section right
```

## Commands

```bash
omarchy-shell io.github.acrogenesis.theme-scheduler status
omarchy-shell io.github.acrogenesis.theme-scheduler enable
omarchy-shell io.github.acrogenesis.theme-scheduler disable
omarchy-shell io.github.acrogenesis.theme-scheduler applyNow
```

## How scheduling behaves

At each day/night boundary, the service applies the configured theme with
`omarchy theme set`. It records that boundary after a successful switch. This
means choosing another theme manually will not be immediately undone; the
scheduler takes control again at the next boundary.

While automatic switching is on, changing the theme for the current day or
night period applies it immediately. The other period's choice takes effect
at its next boundary.

The day and night pickers also offer **Random light theme** and **Random dark
theme**. Omarchy declares the classification as `mode = "light"` or `mode =
"dark"` in each theme's effective `colors.toml`. Themes without that metadata
remain available for explicit selection but are excluded from random choices.
Each picker lists its matching mode first, the opposite mode second, and any
unclassified themes last; themes within every group are alphabetical.

Enable **Randomize theme wallpapers** to pick from the chosen theme's images
each time it is applied, including **Apply scheduled theme now** and middle-click.
This also works with a fixed day or night theme, so its wallpaper can change
without changing its palette. It includes extra images from
`~/.config/omarchy/backgrounds/<theme-slug>/` and avoids the current wallpaper
when another image is available. A theme with one image keeps using it; a theme
without images still applies its palette. The option defaults to off.

The service evaluates the wall clock every minute. If the computer sleeps
through a boundary or Omarchy Shell starts later, it applies the theme for
the current period when it resumes.

### Local data limits

The scheduler reads up to 16 KiB each from its settings and Omarchy's shared
weather file, and up to 1 KiB from the active theme name. If the settings
file is oversized or contains invalid JSON, switching pauses. The scheduler
leaves the file untouched and reloads it when you fix it. An oversized weather
file falls back to the system timezone.

The picker scans up to 256 theme directories, starting with user themes.
It reads at most the first 64 KiB of each `colors.toml`. Wallpaper selection
uses a single pass over the entire gallery, so images near the end remain
eligible without storing a list of paths.

## Solar scheduling

Choose **Sunrise & sunset** in the panel. There is usually nothing else to set:
the panel names the location it is using, and offers coordinate fields only if
you want to override it.

Sunrise and sunset are computed on the spot with the NOAA solar position
algorithm, so there is no network request, no cached almanac to go stale, and
no IP geolocation. It works at boot before Wi-Fi associates, on a plane, and
with the network disconnected entirely.

The panel shows the computed times for today so you can check them against an
almanac at a glance. Optional offsets shift the switch relative to the sun by up
to two hours in either direction, for anyone who wants dark half an hour before
sunset.

### Where the location comes from

Coordinates are taken from the first of three sources that has them:

1. **Coordinates entered in this panel.** Only these are saved to the plugin's
   own config.
2. **Omarchy's shared location**, at
   `~/.local/state/omarchy/settings/weather.json` — the same file the weather
   panel uses. Set it once and both follow it:
   ```bash
   omarchy-weather-location --set "Melbourne" -37.8136,144.9631
   ```
3. **Your system timezone.** `tzdata` records the coordinates of each zone's
   reference city, so `Australia/Melbourne` resolves to Melbourne without
   anything being configured at all. This is why the plugin generally works
   correctly the moment it is installed.

Nothing inherited is ever copied into the plugin's config, so changing your
weather location or your timezone moves the sun immediately. Clearing the
coordinate fields returns to whatever the system provides.

Coordinates only need to be roughly right: a whole degree of latitude moves
sunrise by two or three minutes, so a nearby city is fine — which is exactly
why a timezone is a good enough answer.

If no source has a location, the fixed times take over, as they do in the two
cases where sun-derived boundaries cannot describe a schedule — polar days when
the sun never rises or never sets, and days inside the polar circles when
sunrise and sunset fall either side of local midnight.

## Development

The portable checks use Node.js, Bash and ShellCheck.

```bash
node tests/test_manifest.js
node tests/test_schedule.js
shellcheck ./*.sh tests/*.sh
bash tests/test_small_file.sh
bash tests/test_theme_catalog.sh
bash tests/test_theme_apply.sh
bash tests/test_timezone_location.sh
```

On Omarchy, also run the manifest validator, Qt 6 lint with real shell
imports, and the Quickshell service test. The service test runs in a
temporary home and replaces theme commands with a test double.

```bash
omarchy plugin validate .
bash tests/lint_qml.sh
bash tests/test_service.sh
```

## License

MIT
