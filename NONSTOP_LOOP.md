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

## Current state (as of 2026-12-31, iteration 9) — ACTIVE
- Repo on `main` @ `83b2e45`. 138/138 tests green, analyze clean, release build OK.
- DONE this mission: resize-lag fixes `274639a`+`4eba0f4` (Kuro testing); P1 command
  center `1ff4189` (two-column layout, hero ring, top-bar nav); P2 motion `05f329d`
  (PressableScale micro-interactions, spring phase transitions, celebration choreography);
  P3 instantness+shortcuts `9ab9991` (digit 1/2/3 phase jumps matching mouse parity,
  Space start/pause toggle, Esc stop, S skip, Ctrl/Meta/Alt guard, tooltips on all
  hotkeyed controls, optimistic task completion — 0 dead frames found in audit);
  P4 desktop-native `1f594e3` (tray menu parity w/ run state + live tooltip,
  task-row right-click context menu (mark done / start focus), mini-mode palette
  parity, onAccent token; visual evidence via goldens test/goldens/p4_context_menu.png
  + p4_mini_mode.png regenerated with
  `flutter test test/p4_visual_test.dart --update-goldens`);
  P5 audio+notifications `83b2e45` (per-phase chime identity: buildFocusDoneWav
  E5→B5 two-note reward + buildBreakOverWav A4-C#5-E5 arpeggio in sound_service.dart;
  playFocusComplete/playBreakOver gate on playAlarmSound; brand-voice copy single source
  lib/services/notification_copy.dart used by OS toast + in-app banner; tests in
  sound_service_test + notification_copy_test).
- Gemini pair channel is UNRELIABLE this session: her P4-review reply stalled on a
  collapsed thinking node (never rendered a body); P5 contract was sent via
  execCommand('insertText') on div.ql-editor + click button[aria-label="Send message"]
  (uid fills go stale instantly on this page). Check her replies async next wake-up.
- ENV QUIRK (documented, do not re-debug): this VM's desktop hit-testing is broken —
  WindowFromPoint returns nothing over the app; synthetic mouse_event/PostMessage
  clicks never reach the Flutter child; SendKeys only works while no route is open
  (canPop() gate in _handleKeyEvent); the app's GL surface presents sporadically
  (min/restore via tool/min_restore.ps1 forces a repaint). Live interactive
  screenshots are unreliable → use widget-test goldens for visual evidence.
- Next: P6 final polish pass (icon set, app icon/branding, empty states, onboarding
  flow, settings UX; cross-check vs Focusbooster/Session/BeatTheme/Pomofocus parity).
  Draft P6 contract, send to Gemini, fold answers, implement.
- Note: app instance (debug, pid varies) has a RUNNING timer from Kuro's testing.

## Verify bar (every slice)
`flutter analyze && flutter test` green before commit; commit directly; push only on
release cuts. Visual changes get screenshot verification before reporting.
