# Pomodoro Tracker

[![CI](https://github.com/kurodamaria/pomodoro_tracker/actions/workflows/ci.yml/badge.svg)](https://github.com/kurodamaria/pomodoro_tracker/actions/workflows/ci.yml)

A local-first desktop pomodoro timer for Windows (Flutter). No accounts, no
cloud sync, no telemetry, no third-party integrations — every task, session,
setting and backup lives in files on your machine.

## Download

Grab the portable ZIP from the
[latest GitHub release](https://github.com/kurodamaria/pomodoro_tracker/releases/tag/v1.1.0),
unzip anywhere, and run `pomodoro_tracker.exe` — no installer needed.

The binary is unsigned, so Windows SmartScreen may show "Windows protected
your PC" on first launch: click **More info → Run anyway**. Everything stays
local; see the privacy note below.

## v1.1.0 features

- **Focus timer** — `pomodoro`, `shortBreak` and `longBreak` phases with
  start / pause / resume / stop / skip, wall-clock-accurate countdowns and
  automatic phase transitions.
- **TODO & Scheduler** — `today`, `inbox`, `tomorrow`, `week` and `later`
  buckets; custom color-coded categories; the active task's title and
  remaining pomodoro estimate surface on the timer.
- **Keyboard shortcuts** — see the table below; guarded while typing and while
  any dialog is open; every hotkeyed control carries a tooltip.
- **Desktop-class command center** — two-column layout with a hero timer ring,
  top-bar navigation, and desktop affordances throughout (no mobile look).
- **Spring-based motion** — phase transitions, press/hover micro-interactions on
  every control, and a celebration choreography on task completion.
- **Desktop-native integration** — system-tray menu mirrors the timer run state
  with a live tooltip; task rows support right-click context menus (mark done /
  start focus); Mini Mode shares the main palette.
- **Per-phase audio identity** — distinct focus-complete and break-over chimes,
  previewable from Settings → Notifications; brand-voice notification copy is a
  single source shared by OS toasts and in-app banners.
- **Designed empty states & onboarding visuals** — icon-chip placeholders for
  every empty list and a progress-dot first-run guide.
- **Mini Mode** — compact 300×180 always-on-top countdown card with resizing
  locked while active; exiting restores your previous window size.
- **System tray** — closing the window hides to tray; the timer keeps running.
- **Native Windows notifications** — phase-complete toasts (WinToast),
  optional session summary.
- **Offline brown noise** — deterministic pure-Dart generated noise bed
  during focus sessions; zero binary assets, zero dependencies.
- **Statistics & session notes** — local streaks, daily averages, per-session
  reflection notes; RFC 4180 CSV export.
- **JSON backup & restore** — full state (settings, tasks, sessions) as
  schema-v1 JSON: copy to clipboard, paste-and-validate restore.
- **First-run guide** — three-step onboarding, re-openable from Settings.

## What's new in 1.1.0

- Desktop-class overhaul: command-center two-column layout, hero timer ring,
  top-bar navigation, desktop affordances and density.
- World-class motion pass: spring phase transitions, micro-interactions on
  every control, celebration choreography, 60 fps intent.
- Perceived-instantness pass: optimistic UI, keyboard-driven operation with
  tooltips on every hotkeyed control, zero dead frames found in audit.
- Desktop-native pass: tray menu parity with live tooltip, task context menus,
  Mini Mode palette parity, onboarding re-openable from Settings.
- Audio & notification design: per-phase chime identity with previews, and a
  single brand-voice copy source for OS toasts and in-app banners.
- Final polish: designed empty states everywhere, progress-dot onboarding,
  verified app/tray icons, regression goldens for the context menu and Mini.

## Keyboard shortcuts

| Key   | Action                                  |
| ----- | --------------------------------------- |
| `Space` | Start / pause / resume the timer      |
| `1` / `2` / `3` | Jump to pomodoro / short break / long break |
| `S`     | Skip the current phase                 |
| `Esc`   | Stop the timer (dismisses the Mini celebration first) |
| `M`     | Toggle Mini Mode (always-on-top card)  |

Shortcuts are ignored while a text field has focus.

## Local-first privacy guarantee

All state is persisted locally (`shared_preferences` + local files): tasks,
session history, stats, settings, onboarding flag. Nothing leaves the machine
unless you explicitly export a backup JSON or a CSV. Uninstall removes every
byte of data with the app.

## Building & packaging

```sh
flutter pub get
flutter run -d windows        # desktop run
flutter analyze               # lint gate (must stay clean)
flutter test                  # unit + widget tests (140 at v1.1.0)
flutter build windows --release
```

Repeatable packaging (portable ZIP + SHA-256 + optional Inno Setup installer):

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File tool/package_windows.ps1
```

Outputs into gitignored `dist/`:

- `PomodoroTracker-v<version>-windows-x64/` — staged portable bundle
- `PomodoroTracker-v<version>-windows-x64.zip` + `.zip.sha256`
- `PomodoroTracker-v<version>-windows-x64-setup.exe` when Inno Setup 6 is
  installed (per-user install, no UAC prompt; otherwise a clean info notice)

## Architecture

- `lib/models/` — immutable data classes with `copyWith`.
- `lib/state/` — `ChangeNotifier` controllers (timer, tasks, stats, settings);
  no timers or business logic inside widgets.
- `lib/services/` — desktop window management (Mini Mode), local storage,
  sound, tray, backup codec.
- `lib/screens/`, `lib/widgets/` — small composable widgets.
- `lib/theme/app_theme.dart` — all colors, typography and theme tokens.
- `tool/` — `package_windows.ps1` (release packaging), `installer.iss`
  (Inno Setup), `snapshot.py` (architectural snapshot), `probes/` (one-off
  Win32/visual diagnostic scripts kept for history).