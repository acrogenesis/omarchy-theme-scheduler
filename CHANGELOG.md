# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

## [0.5.1] - 2026-12-29

- [Fix] Bound raw file reads before data enters Quickshell. Pause scheduling on invalid settings and resume after the file is repaired.
- [Fix] Cap theme discovery at 256 directories and process the catalog one row at a time.
- [Fix] Sample wallpapers in a single pass and check for manual theme changes before applying the result.

## [0.5.0] - 2026-12-29

- [Breaking] The plugin ID and IPC target are now `io.github.acrogenesis.theme-scheduler`.
  Follow the [one-time migration](README.md#upgrading-from-040-or-earlier) to keep using your saved schedule.
- [Fix] Size the widget to the bar on all four screen edges. Fit the panel to the available height.
- [Fix] Bind the panel directly to the scheduler and avoid Qt 6.12 property collisions.
- [Fix] Keep markup from theme and location names out of shared controls and tooltips.

## [0.4.0] - 2026-12-29

- [Feature] Optional random wallpaper variants for fixed and random scheduled themes.
- [Feature] Apply edits to the current period's theme immediately while automatic switching is on.
- [Fix] Wait for the theme catalog before resolving random choices at startup.
- [Fix] Wait for the solar location on startup to avoid an unnecessary theme change.
- [Fix] Choose random wallpapers after theme hooks finish moving images.
- [Fix] Use Omarchy's palette for the panel's fallback colors on Qt 6.12.
- [Fix] Timezone location lookup follows Debian/Ubuntu zoneinfo symlinks.

## [0.3.0] - 2026-08-16

### Added

- [Feature] Sunrise and sunset schedule mode using local NOAA solar times.
- [Feature] Location inherited from the weather panel, then the system timezone.
- [Feature] Sunrise and sunset offsets of up to two hours.

## [0.2.0] - 2026-08-13

### Added

- Random day and night theme selections based on Omarchy's `colors.toml` mode metadata.
- Theme pickers grouped by preferred mode with alphabetical ordering within each group.

## [0.1.0] - 2026-08-13

### Added

- Automatic switching between independently selected day and night themes.
- Local-time schedules configurable in 15-minute increments.
- Catch-up after sleep, restart, or a missed schedule boundary.
- Overnight schedule support.
- Manual theme overrides that remain active until the next boundary.
- Omarchy bar panel with enable/disable controls and an apply-now action.
- Sun and moon bar indicators, dimmed while automation is disabled.
- Shell IPC commands for status, enable, disable, and immediate application.
- Persistent configuration under `~/.config/omarchy/theme-scheduler/`.
- Scheduling unit tests and GitHub Actions CI.

[Unreleased]: https://github.com/acrogenesis/omarchy-theme-scheduler/compare/v0.5.1...HEAD
[0.5.1]: https://github.com/acrogenesis/omarchy-theme-scheduler/compare/v0.5.0...v0.5.1
[0.5.0]: https://github.com/acrogenesis/omarchy-theme-scheduler/compare/v0.4.0...v0.5.0
[0.4.0]: https://github.com/acrogenesis/omarchy-theme-scheduler/compare/45f4720110d566db8078a59785244af37613ec92...v0.4.0
[0.3.0]: https://github.com/acrogenesis/omarchy-theme-scheduler/compare/v0.2.0...45f4720110d566db8078a59785244af37613ec92
[0.2.0]: https://github.com/acrogenesis/omarchy-theme-scheduler/compare/b01e7f6d13f258c0b4e58f3116d275eeea981035...v0.2.0
[0.1.0]: https://github.com/acrogenesis/omarchy-theme-scheduler/tree/b01e7f6d13f258c0b4e58f3116d275eeea981035
