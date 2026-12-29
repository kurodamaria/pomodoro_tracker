# pomodoro_tracker

A local-first desktop pomodoro tracker built with Flutter (verified on Windows).
No accounts, no cloud sync, no third-party integrations — everything lives in
local storage on your machine.

## Features

- **Interval timer** — `pomodoro`, `shortBreak` and `longBreak` phases with
  start / stop / skip, phase transitions and local session statistics.
- **TODO & Scheduler** — task lists for `today`, `inbox`, `tomorrow`, `week`
  and `later`; the active task's title, remaining pomodoro count and estimated
  finish time surface on the timer surfaces.
- **Mini Mode (dock mode)** — a compact 300×180 always-on-top card showing the
  countdown and active task. Window resizing is locked while in Mini Mode
  (maximize disabled); exiting restores the previously saved window size.
- **System tray** — tray icon with a context menu and live timer state, plus
  window show/hide behavior.
- **Statistics & settings** — local session stats and local app, timer and
  audio preferences (including sound cues).

## Architecture

- `lib/models/` — immutable data classes with `copyWith`.
- `lib/state/` — `ChangeNotifier` controllers (timer, tasks, stats, settings);
  no business logic or timers inside widgets.
- `lib/services/` — desktop window management (Mini Mode), local storage,
  sound, tray.
- `lib/screens/`, `lib/widgets/` — small composable widgets.
- `lib/theme/app_theme.dart` — all colors, typography and theme tokens.

## Tooling

- `tool/snapshot.py` — zero-dependency architectural snapshot of the repo
  (git state, direct dependencies, per-file `lib/` API declarations, test
  counts). Run with `python tool/snapshot.py`; output goes to stdout
  (`tool/snapshot_output.txt` is a gitignored dump).

## Development

```sh
flutter pub get
flutter run -d windows      # desktop run
flutter analyze             # lint gate
flutter test                # 57 unit/widget tests
```