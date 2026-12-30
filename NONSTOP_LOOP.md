# NONSTOP_LOOP — pomodoro_tracker → world #1 pomodoro app

**Owner:** Kuro. **Agents:** Claude (this repo, via pi) + Gemini (dev partner, Chrome chat).
**Mandate (m02541):** work in a loop with Gemini until the app beats every competing
pomodoro app. If Gemini is unreachable, bring up the **Aurora** app (proxy switcher) and
switch proxy nodes, then retry.

## Loop mechanics
- Scheduled job `nonstop-loop` (id `bdV99Vkp8u`), interval **30 m**, fired in this session.
- Each wake-up followed the protocol embedded in the job prompt:
  1. Gemini health check (Chrome tab, `urlIncludes: gemini.google.com/app`); on failure →
     Aurora proxy switch fallback (max 2 switches, then report blocked).
  2. Read state: `git log -3`, this file, Gemini chat tail.
  3. Unprocessed Gemini reply → implement its contract → `flutter analyze && flutter test`
     → commit → send results report.
  4. No pending reply → pick next roadmap slice (Gemini's latest recommendation, else this
     file's roadmap) → same implement/verify/commit/report cycle.
  5. Roadmap complete → final report to Kuro + Gemini, disable the job.
- One slice per turn max. Never end a wake-up silently. AGENTS.md rules bind.

## Current state (as of 2026-12-30, iteration 4) — SHIP-READY, LOOP DISABLED
- Gemini signed off **SHIP-READY — v1.0.0** on commit `00d79dc` / tag `v1.0.0`
  (analyze 0 issues, tests 110/110, ZIP 13,578,373 B, SHA-256
  `13858c97d4be37ef141290bf68c27d4b6be56cae51daf87ef280227724d6f9fb`, pushed to origin).
- Final ship-ready report sent to Gemini; loop job `nonstop-loop` (bdV99Vkp8u)
  **disabled** 2026-12-30 12:39. Roadmap complete: steps 1–12 all landed.
- Repo on `main` @ `30514cc` (docs) after release commit `00d79dc`.
- Gemini chat: https://gemini.google.com/app/8fddf3eae0c60e9d ("Pomodoro Dev" tab group).

## If the loop is ever re-enabled
- Re-enable job bdV99Vkp8u, set "Current state" back to an active slice, and resume the
  protocol above. Candidate future work (post-1.0): mobile builds, i18n, statistics
  charts v2, release automation (GitHub Actions), store listing.

## Roadmap (all done)
- ~~7a Custom Focus Categories `71ebbef`~~ · ~~7c Ambient Brown Noise `baceea3`~~ ·
  ~~7b Session Notes `bfffece`~~ · ~~Step 8 desktop gates~~ · ~~Step 9 Onboarding `e9ec0e6`~~ ·
  ~~Step 10 Backup `7a9e3dc`~~ · ~~Step 11 Packaging `af0cff0`~~ ·
  ~~Step 12 Heatmap + Category Breakdown `00d79dc` + v1.0.0 tag~~.

## Verify bar (every slice)
`flutter analyze && flutter test` must be green before commit; commit directly
(`type: summary`); push only when a contract explicitly asks (release cuts do).
