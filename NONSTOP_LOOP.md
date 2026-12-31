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

## Current state (as of 2026-12-31, iteration 12) — ACTIVE, AWAITING KURO GO/NO-GO
- Repo on `main` @ `88c697f`, tag `v1.1.0`, pushed to origin (release cut).
- P7 RELEASE CUT DONE: pubspec 1.1.0+2, README rewritten for P1–P6 (What's new
  section, full shortcut table incl. 1/2/3/Esc, 140-test count),
  tool/package_windows.ps1 PACKAGE OK →
  `dist/PomodoroTracker-v1.1.0-windows-x64.zip` SIZE=13598904 bytes,
  SHA256=b28f840f25953d2de72dd81d1a3ea28260a7fa22b478378a652e318193e79215.
  Inno Setup not installed on this VM → installer skipped (script prints info).
- Roadmap P1–P7 COMPLETE. 140/140 tests green, analyze clean, release build OK.
- Awaiting Kuro's go/no-go on world-#1 status. If she ships feedback, fold it as
  a new slice; if she declares world #1 or says stop, disable the loop job.
- Gemini pair channel UNRELIABLE: send via chrome_evaluate execCommand('insertText')
  on div.ql-editor + chrome_click button[aria-label="Send message"]; uid fills go
  stale instantly. Her last reply = P6 approval (folded in `3ec62d8`).
- ENV QUIRK (documented, do not re-debug): this VM's desktop hit-testing is broken —
  WindowFromPoint returns nothing over the app; synthetic mouse_event/PostMessage
  clicks never reach the Flutter child; SendKeys only works while no route is open
  (canPop() gate in _handleKeyEvent); the app's GL surface presents sporadically
  (min/restore via tool/min_restore.ps1 forces a repaint). Live interactive
  screenshots are unreliable → use widget-test goldens for visual evidence.
- P6 COMPLETE this iteration: Gemini's P6 review folded (`3ec62d8`) — empty-state
  body → 'Press Space or add a task above to begin.', By-Category empty headline →
  'No sessions in this range', Semantics('Step N of M') around the onboarding dot
  row; plus chime preview buttons (keys preview_focus_chime/preview_break_chime) in
  Settings > Notifications wired through AppShell.soundService → SettingsScreen.soundService, spy-covered by the new test. Parity cross-check CLOSED: Focusbooster
  (category focus), Session (desktop/tray), BeatTheme (motion/tokens), Pomofocus
  (task-driven pomodoro) feature parity all present via P1–P5.
- After Kuro's verdict: either fold feedback slices or disable the loop job.
- Note: app instance (debug, pid varies) has a RUNNING timer from Kuro's testing.

## Verify bar (every slice)
`flutter analyze && flutter test` green before commit; commit directly; push only on
release cuts. Visual changes get screenshot verification before reporting.
