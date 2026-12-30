# Pomodoro Tracker

A local-first desktop pomodoro timer for Windows (Flutter). No accounts, no
cloud sync, no telemetry, no third-party integrations — every task, session,
setting and backup lives in files on your machine.

## v1.0.0 features

- **Focus timer** — `pomodoro`, `shortBreak` and `longBreak` phases with
  start / pause / resume / stop / skip, wall-clock-accurate countdowns and
  automatic phase transitions.
- **TODO & Scheduler** — `today`, `inbox`, `tomorrow`, `week` and `later`
  buckets; custom color-coded categories; the active task's title and
  remaining pomodoro estimate surface on the timer.
- **Keyboard shortcuts** — see the table below; guarded while typing.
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

## Keyboard shortcuts

| Key   | Action                                  |
| ----- | --------------------------------------- |
| `Space` | Start / pause / resume the timer      |
| `S`     | Stop the current pomodoro              |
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
flutter test                  # unit + widget tests (101 at v1.0.0)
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
  (Inno Setup), `snapshot.py` (architectural snapshot).