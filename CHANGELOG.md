# Changelog

All notable changes to this project are documented here.
Format follows [Keep a Changelog](https://keepachangelog.com/); versions follow
semver with a Windows build number.

## [1.1.0] - 2026-12-31

World #1 desktop-class overhaul (mission phases P1–P7). 140/140 tests green,
analyze clean, portable ZIP + smoke-tested standalone bundle.

### Added
- Command-center two-column desktop layout with hero timer ring and top-bar
  navigation; desktop affordances and density throughout (P1).
- Spring-based motion system: phase transitions, press/hover micro-interactions
  on every control, celebration choreography (P2).
- Keyboard-first operation: `1`/`2`/`3` phase jump, `Space` start/pause, `S`
  skip, `Esc` stop, tooltips on every hotkeyed control; optimistic task
  completion with zero dead frames (P3).
- Desktop-native integration: tray menu mirrors run state with a live tooltip,
  task-row right-click context menus (mark done / start focus), Mini Mode
  palette parity (P4).
- Per-phase audio identity: distinct focus-complete and break-over chimes with
  in-Settings previews; single brand-voice copy source shared by OS toasts and
  in-app banners (P5).
- Designed empty states for every empty list; progress-dot first-run guide with
  per-step icons and screen-reader step labels (P6).
- `CHANGELOG.md`, tracked diagnostic scripts under `tool/probes/`.

### Changed
- Window resizing during interactive drags is coalesced to ~125 Hz and child
  mouse-moves are dropped mid-drag, fixing resize lag (Windows feedback loop).
- Release packaging: `tool/package_windows.ps1` produces the portable bundle,
  checksum and (when Inno Setup is present) the installer.

## [1.0.0] - 2026-12-30

Initial local-first release.

### Added
- Focus timer (`pomodoro`, `shortBreak`, `longBreak`) with start / pause /
  resume / stop / skip, wall-clock-accurate countdowns, automatic transitions.
- TODO & Scheduler buckets (`today`, `inbox`, `tomorrow`, `week`, `later`),
  color-coded categories, active-task surface on the timer.
- Mini Mode (300×180 always-on-top card, resizing locked while active).
- System tray hide-on-close with the timer keeping running.
- Native Windows notifications; offline deterministic brown noise bed.
- Statistics, streaks, session notes, CSV export; schema-v1 JSON backup/restore.
- Three-step first-run guide; keyboard shortcuts (`Space`, `S`, `M`).
