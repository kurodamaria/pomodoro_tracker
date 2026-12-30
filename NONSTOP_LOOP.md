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

## Current state (as of 2026-12-30, iteration 3) — ROADMAP COMPLETE
- Steps 1–6 verified on `main`; 7a `71ebbef`, 7c `baceea3` (+`361fa08`,`1edbcca`),
  7b `bfffece` (+`57977b0`), Step 8 desktop gates, Step 9 onboarding `e9ec0e6`,
  Step 10 backup `7a9e3dc`, Step 11 packaging `af0cff0` (+`d48800f`),
  Step 12 heatmap/breakdown `00d79dc`.
- **v1.0.0 CUT:** annotated tag `v1.0.0` created and pushed; `main` pushed
  (79e3173..00d79dc) to origin (pushing contract-approved for release cuts).
  `dist\PomodoroTracker-v1.0.0-windows-x64.zip` 13,578,373 B,
  SHA256 `13858c97d4be37ef141290bf68c27d4b6be56cae51daf87ef280227724d6f9fb`.
- `flutter analyze` 0 issues; `flutter test` **110/110**.
- Step 12 results report **SENT** to Gemini (chat tail 2026-12-30 ~12:37);
  awaiting her ship-ready verdict or next slice.
- Gemini chat: https://gemini.google.com/app/8fddf3eae0c60e9d ("Pomodoro Dev" tab group).

## Next action (iteration 4)
- Process Gemini's reply to the Step 12 report:
  - **Ship-ready verdict** → send final ship-ready report to Kuro + Gemini,
    `schedule_prompt action=disable jobId=nonstop-loop`, stop.
  - **New contract** → implement it (one slice), verify, commit, report.
- If no reply arrives: re-check Gemini health (Aurora proxy fallback if down);
  if still nothing, idle until next wake.

## Roadmap (all done)
- ~~7a Custom Focus Categories `71ebbef`~~ · ~~7c Ambient Brown Noise `baceea3`~~ ·
  ~~7b Session Notes `bfffece`~~ · ~~Step 8 desktop gates~~ · ~~Step 9 Onboarding `e9ec0e6`~~ ·
  ~~Step 10 Backup `7a9e3dc`~~ · ~~Step 11 Packaging `af0cff0`~~ ·
  ~~Step 12 Heatmap + Category Breakdown `00d79dc` + v1.0.0 tag~~.

## Verify bar (every slice)
`flutter analyze && flutter test` must be green before commit; commit directly
(`type: summary`); push only when a contract explicitly asks (release cuts do).