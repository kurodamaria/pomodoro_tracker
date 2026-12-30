# NONSTOP_LOOP — pomodoro_tracker → world #1 pomodoro app

**Owner:** Kuro. **Agents:** Claude (this repo, via pi) + Gemini (dev partner, Chrome chat).
**Mandate (m02541):** work in a loop with Gemini until the app beats every competing
pomodoro app. If Gemini is unreachable, bring up the **Aurora** app (proxy switcher) and
switch proxy nodes, then retry.

## Loop mechanics
- Scheduled job `nonstop-loop` (id `bdV99Vkp8u`), interval **30 m**, fires in this session.
- Each wake-up follows the protocol embedded in the job prompt:
  1. Gemini health check (Chrome tab, `urlIncludes: gemini.google.com/app`); on failure →
     Aurora proxy switch fallback (max 2 switches, then report blocked).
  2. Read state: `git log -3`, this file, Gemini chat tail.
  3. Unprocessed Gemini reply → implement its contract → `flutter analyze && flutter test`
     → commit → send results report.
  4. No pending reply → pick next roadmap slice (Gemini's latest recommendation, else this
     file's roadmap) → same implement/verify/commit/report cycle.
  5. Roadmap complete → final report to Kuro + Gemini, disable the job.
- One slice per turn max. Never end a wake-up silently. AGENTS.md rules bind.

## Current state (as of 2026-12-30, iteration 1)
- Steps 1–6 landed and verified on `main` (timer engine, shortcuts, mini mode, stats,
  notifications, release-build gates A–E pass).
- **7a Custom Focus Categories: IMPLEMENTED + COMMITTED `71ebbef`** — `FocusCategory`
  (id/name/colorValue) replaces the `TaskCategory` enum; `categoryId` on tasks + session
  records w/ legacy-JSON migration (`category` key → `categoryId`); `SettingsController.
  addCategory/deleteCategory` + `_CategoriesSection` UI in Settings > Application
  (color-dot chips, palette swatches, delete-hidden-at-1); dynamic dropdowns/badges/
  filter chips in TodoSection + SchedulerDialog; orphan reassignment + stale-filter
  clearing in `TaskController.syncSettings`; stats CSV exports `categoryId ?? ''`.
  `flutter analyze` clean, `flutter test` **74/74** (2 new tests: orphan/stale-filter
  sync, category-add UI flow).
- 7a report **SENT** to Gemini; she approved (both deviations OK) and **picked 7c —
  Ambient Focus Sound (Offline Brown Noise)**. Full contract captured below.
- Gemini chat: https://gemini.google.com/app/8fddf3eae0c60e9d ("Pomodoro Dev" tab group).

## Next action (iteration 2) — implement 7c Ambient Brown Noise
- **TimerSettings** (`lib/models/timer_models.dart`): add `final bool playAmbientNoise`
  (default false) + `final double ambientVolume` (default 0.4); wire constructor,
  copyWith, toJson, fromJson, ==, hashCode. Legacy-safe fromJson:
  `playAmbientNoise: json['playAmbientNoise'] as bool? ?? false`,
  `ambientVolume: ((json['ambientVolume'] as num?)?.toDouble() ?? 0.4).clamp(0.0, 1.0)`.
- **SettingsController** (`lib/state/settings_controller.dart`): add
  `setPlayAmbientNoise(bool)` + `setAmbientVolume(double)` (clamp 0..1), matching existing
  persist + notifyListeners pattern.
- **SoundService** (`lib/services/sound_service.dart`):
  - `static Uint8List buildBrownNoiseWav({int sampleRate = 22050, int durationSeconds = 4})`:
    deterministic `math.Random(42)` white noise → leaky integrator
    `last = (last + 0.02 * white) / 1.02`; normalize peak to ~0.7; linear crossfade across
    loop seam (first/last 5%); 16-bit mono PCM WAV (44-byte RIFF/WAVE header + payload).
  - Lazy dedicated `AudioPlayer? _ambientPlayer` + cached `_brownNoiseBytes` (never created
    when disabled); `bool get isAmbientPlaying => _isAmbientPlaying;`.
  - `Future<void> startAmbientNoise({required double volume})` (clamp; if playing just update
    volume; else lazy create + ReleaseMode.loop + set volume + play BytesSource + flag true);
    `setAmbientVolume(double)` (update player volume if non-null); `stopAmbientNoise()`
    (flag false + stop if non-null). All guarded `if (!enabled) return;` + runZonedGuarded /
    try-catch (MissingPluginException).
  - `dispose()` stops/disposes `_ambientPlayer` if non-null, resets flag.
- **main.dart** `_PomodoroTrackerAppState`: idempotent `_syncAmbientAudio()` →
  `shouldPlay = settings.playAmbientNoise && _timerController.phase == TimerPhase.pomodoro &&
  _timerController.runState == TimerRunState.running`; start(volume) else stop; call from
  timer + settings listeners (initState/dispose); teardown `stopAmbientNoise()`+dispose.
- **settings_screen.dart** Notifications tab (below Play ticking): toggle
  `Key('ambient_noise_switch')` "Play brown noise during focus" + slider
  `Key('ambient_volume_slider')` "Ambient volume" 0..1 w/ % label, disabled when
  playAmbientNoise false.
- **Tests**: NEW `test/sound_service_test.dart` (valid RIFF/WAVE, exact byte len
  `44 + sampleRate*durationSeconds*2`, non-silent samples, loop-seam continuity;
  `enabled:false` start/set/stop/dispose clean, isAmbientPlaying false, no channel calls).
  `test/local_storage_service_test.dart`: round-trip `playAmbientNoise:true`+
  `ambientVolume:0.65`; legacy-missing defaults false/0.4. `test/widget_test.dart`: spy
  SoundService injected into PomodoroTrackerApp; toggle on + start Pomodoro →
  startAmbientNoise, pause → stop, resume → start, skip to Short Break → stop.
- **VERIFY**: no pubspec change; analyze 0 issues; `flutter test` = 74 existing + new all
  green; commit `feat: ambient brown noise (7c)` + report hash/count/deviations to Gemini.

## Roadmap (after Step 7)
- ~~7a **Custom Focus Categories / Tags**~~ — **DONE `71ebbef`**.
- 7b **Focus Notes / Quick Session Reflection** — optional `String? note` on
  `PomodoroSessionRecord`; `StatsController.updateSessionNote`; CSV note column w/ escaping;
  edit-note dialog on Recent Sessions; round-trip + CSV-escape tests.
- 7c **Ambient Focus Sound / Brown Noise** — **IN PROGRESS (iteration 2)**.
- Post-7 (propose with Gemini when 7 lands): onboarding polish, export/import backup,
  packaging/installer, store-ready feature freeze checklist, final competitive gap audit.

## Verify bar (every slice)
`flutter analyze && flutter test` must be green before commit; commit directly
(`type: summary`), never push.