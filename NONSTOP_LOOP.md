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

## Current state (as of 2026-12-31, iteration 5) — ACTIVE
- Repo on `main` @ `398ffcb` (F2 smooth resize + themed gutter). 111/111 tests green.
- Gemini signed off SHIP-READY on v1.0.0 previously; loop re-enabled for the polish mission.
- P1 contract SENT to Gemini (command-center redesign: hero timer + ring, type scale,
  dark-first tokens, custom components, motion spec; questions a–d on layout/theming).
  Next wake: read her reply, fold answers in, implement P1.
- Audit evidence: main view crams content top-left ~30% of 880x720; tiny boxed timer;
  default Material controls; bolted-on stats/settings; no brand identity.

## Verify bar (every slice)
`flutter analyze && flutter test` green before commit; commit directly; push only on
release cuts. Visual changes get screenshot verification before reporting.
