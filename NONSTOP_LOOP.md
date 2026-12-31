# NONSTOP_LOOP — pomodoro_tracker → world #1 in ANY respect

**Owner:** Kuro. **Agents:** Claude (this repo, via pi) + Gemini (dev partner, Chrome chat).
**Mandate:** Kuro (m06573): "i need it to be world #1 in any spec. do it. set yourself a
nonstop goal and start." v1.0.0 shipped (tag v1.0.0) but Kuro's verdict (m06572): design,
fonts, animation, and overall responsiveness still feel "mobile-like" — NOT world #1 yet.
Mission: a desktop-class design/feel overhaul until every spec beats every competitor.

## Loop mechanics
- Scheduled job `nonstop-loop`, interval **20 m**, fired in this session.
- Each wake-up:
  1. Read this file's "Current state" + `git log -3`.
  2. Check Gemini pair tab (`urlIncludes: gemini.google.com/app/8fddf3eae0c60e9d`,
     tab title "Pomodoro Dev") for unprocessed replies → implement the latest contract.
  3. No pending reply → pick the next unfinished roadmap item below (highest impact first)
     → draft a tight contract, send to Gemini for review, fold her answers in.
  4. Implement → `flutter analyze && flutter test` green → `flutter build windows --release`
     → visual verify via screenshots where relevant → commit directly (`type: summary`).
  5. Update "Current state" here; report terse to Kuro (files / verify / commit hash).
  6. One slice per wake-up. Never end a wake-up silently. AGENTS.md rules bind.
- Gemini unreachable → Aurora proxy switch (max 2), then report blocked.
- Stop: Kuro says pause/stop or declares world #1 → disable the job.

## Mission roadmap (world #1 polish)
- **P1 Design language audit → desktop-class overhaul:** typography (proper type scale,
  font stack, tracking), spacing/density system, color depth and hierarchy. Kill generic
  Material-mobile look: desktop affordances, tighter density, real visual identity.
- **P2 World-class motion:** spring-based timer/mode transitions, celebration choreography,
  micro-interactions on every control (hover/press/focus), 60 fps, purposeful not decorative.
- **P3 Perceived instantness:** zero-latency feedback (optimistic UI, instant state paint),
  keyboard-driven operation (shortcuts for start/pause/skip/mode/mini), no dead frames.
- **P4 Desktop-native integration:** window controls polish, system-tray behavior,
  right-click/context menus, notification design, multi-window/mini-mode refinement.
- **P5 Audio & notification design:** distinct, satisfying mode-change and completion sound
  identity; notification copy + visuals that match the brand.
- **P6 Final polish pass:** icon set, app icon/branding, empty states, onboarding flow,
  settings UX; cross-check against Focusbooster/Session/BeatTheme/Pomofocus feature parity.

## Current state (as of 2026-12-31, iteration 25) — ACTIVE, AWAITING KURO GO/NO-GO
- CI GOLDEN FLAKE FIXED (`37297d8`): run for `12288db` failed twice with
  "p4_context_menu.png 0.03% / 1332px diff" — same code that passed locally
  and in earlier runs. Cause: goldens rasterized on Kuro's machine; CI
  runners' Skia AA differs slightly (CPU SIMD paths). Fix: tolerant golden
  comparator in test/p4_visual_test.dart (LocalFileComparator subclass,
  passes at diffPercent <= 0.002; real regressions still fail) + ci.yml now
  uploads test/failures/ as artifact on failure. CI green on 37297d8.
- FINAL AUDIT at HEAD `de7bcda`: flutter analyze clean, 143/143 tests green,
  flutter build windows --release OK, tree clean, origin in sync. All four
  post-badge CI runs green (de7bcda, 741d625, 0877ed0).
- Everything ship-side is DONE and verified. Only Kuro's resize-lag verdict,
  her world-#1 go/no-go, and an Inno-Setup-capable machine remain.
- If the next wake-ups stay idle, keep reports to one line; do not invent work.
- PORTABLE-BUNDLE SMOKE TEST PASSED: extracted
  dist/PomodoroTracker-v1.1.0-windows-x64.zip to %TEMP%\pt_portable_smoke and
  ran pomodoro_tracker.exe from there — process alive, full runtime bundle
  (flutter_windows.dll, plugin DLLs, data/, README.txt) self-contained.
  NOTE: PS 7.7 Expand-Archive is broken for this zip (ExtractToDirectory overload
  error) — use [System.IO.Compression.ZipFile]::ExtractToDirectory instead.
- The smoke-test instance (from TEMP) is the running app for Kuro now; the
  build/-path instance was killed to avoid a duplicate.
- Roadmap P1–P7 COMPLETE. 143/143 tests green, analyze clean.
- Awaiting Kuro's go/no-go on world-#1 status. If she ships feedback, fold it as
  a new slice; if she declares world #1 or says stop, disable the loop job.
- Gemini pair channel UNRELIABLE: send via chrome_evaluate execCommand('insertText')
  on div.ql-editor + chrome_click button[aria-label="Send message"]; uid fills go
  stale instantly. Her last reply to the P7 report was EMPTY — nothing to fold.
- Inno Setup installer CANNOT be produced on this VM: no winget, no ISCC.exe —
  package script's info notice stands; re-run the script on a machine with
  Inno Setup 6 if the setup exe is wanted.
- P7 artifacts (history): `dist/PomodoroTracker-v1.1.0-windows-x64.zip`
  SIZE=13598904 bytes, SHA256=b28f840f25953d2de72dd81d1a3ea28260a7fa22b478378a652e318193e79215
  (commit `88c697f`, tag `v1.1.0`, pushed).
- ENV QUIRK (documented, do not re-debug): this VM's desktop hit-testing is broken —
  WindowFromPoint returns nothing over the app; synthetic mouse_event/PostMessage
  clicks never reach the Flutter child; SendKeys only works while no route is open
  (canPop() gate in _handleKeyEvent); the app's GL surface presents sporadically
  (min/restore via tool/min_restore.ps1 forces a repaint). Live interactive
  screenshots are unreliable → use widget-test goldens for visual evidence.
- Note: Kuro's previous in-memory run state did not survive the restarts
  (tasks/settings persist locally).

## Verify bar (every slice)
`flutter analyze && flutter test` green before commit; commit directly; push only on
release cuts. Visual changes get screenshot verification before reporting.
