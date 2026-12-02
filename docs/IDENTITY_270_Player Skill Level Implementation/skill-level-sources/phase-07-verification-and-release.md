# Phase 7 — Verification & Release

**Status:** ✅ Complete
**Parent plan:** `../beachvolleyballhub_skill_level_calculation_sources_plan_V4.md`
**Depends on:** Phases 1–6 complete

## Goal

Prove the whole feature green end-to-end, document what is green, and record
— file by file — what still fails for reasons that predate this work.

## Verification matrix (all run, results recorded)

### Backend

| Suite | Result |
|-------|--------|
| `assessment_sessions_controller_test.rb` | ✅ 33 runs, 0 failures (incl. 5 new Phase 3 tests) |
| `players_controller_test.rb` | ✅ green (eligibility listing + inference) |
| `ranking_consolidations_controller_test.rb` | ✅ 6 new tests green; ❌ 5 pre-existing failures (identical on `main`) |
| `ranking_consolidation_builder_test.rb` | ❌ 4 pre-existing failures (identical on `main`) |
| `player_skill_level_inference_test.rb` | ❌ 2 pre-existing errors (identical on `main`) |
| `db:migrate` / schema | ✅ migration `20261201120000` applied; both columns in `schema.rb` |

New backend tests added by this work: 11 (5 sessions + 6 consolidations), all green.

The 11 pre-existing backend failures share one signature — committed fixture
drift (`ranking_consolidations.yml` `one:` leaking into count assertions;
inference fixtures without rows) — each verified failure-identical on untouched
`main` by stashing the working tree and re-running. Out of scope here.

### Frontend

| Command | Result |
|---------|--------|
| `npx tsc --noEmit` | ✅ clean |
| `npx eslint` on all touched files | ✅ 0 errors (1 pre-existing warning in untouched code) |
| Repo-wide `npm run lint` | ❌ 41 problems, all pre-existing, none in touched files |
| `npx vitest run` on touched areas | ✅ 46 runs, 46 passed (8 new: 3 toggle, 2 row-action, 3 calculate page) |

## Backend work completed in the UI phases (declared here)

Phase 4 required the flag to actually travel, so the create/edit path was
completed as part of this work:

- `assessment_sessions_controller.rb`: `session_params` + `serialize` carry
  the flag; `update` gains the **eligibility-only exception** (flag-alone
  PATCH on a published session by coach-of-record/oversight → 200; anything
  else on a published session → the unchanged 422; anyone else → 403).
- `ranking_consolidations_controller.rb`: same, with `consolidation_params` /
  `consolidation_update_params` / `serialize` carrying the flag.
- `RankingConsolidationBuilder`: `eligible_for_skill_level_calculation:`
  keyword (default `false`, boolean-cast) persisted at create.
- Reachability checked first: `AssessmentSessionPolicy#update?` is
  `management_authority?` (status-independent) and the consolidations update
  has no Pundit gate, so both exceptions are reachable.

## V4 acceptance matrix (final)

| Case | Result |
|------|--------|
| Eligible + published + author/oversight → listed, calculable, toggleable | ✅ tested |
| Ineligible → not listed; direct API → 422 | ✅ tested |
| Published + flag-only PATCH by author/oversight → 200 | ✅ tested, both resources, both directions |
| Published + mixed PATCH → 422, nothing changes | ✅ tested, both resources |
| Published + flag-only PATCH by outsider → 403 | ✅ tested, both resources |
| Draft + flag beside other fields → 200 (normal path) | ✅ tested |
| Toggle never calculates; `PlayerProfile.level` untouched | ✅ by construction (inference is the only writer) |

## Release notes (for the deploy)

- **Deliberate behavior change (V4 decision #5):** every existing source is
  ineligible by default, so the source list is empty until coaches opt in.
  No silent backfill to `true`.
- **New controls:** opt-in checkboxes on both create forms + detail-page
  toggles (author/oversight only); "Calculate level" shortcut on eligible
  published rankings; server score/preview on the calculate page.
- **No breaking reshapes:** grouped `skill_level_sources` kept; rows gain
  `score`/`preview_level`; detail responses gain the flag.

## Residual risk

- The 11 pre-existing backend failures (fixture drift) stay red and will mask
  future regressions in those files until the fixtures are repaired — a good
  first follow-up, separate scope.
- The sibling `canEditProfile` in `src/utils/people.ts` carries the unguarded
  `profile.account?.id === user.account_id` clause (`undefined ===
  undefined` matches), so `people.test.ts` fails on untouched `main` too
  (pre-existing; the new `canCalculateSkillLevel` clause is null-guarded and
  does not share the flaw). For the same reason, the repo-wide suite's
  `PlayerDetail.test.tsx` "hides Edit from a player" and
  `CoachDetail.test.tsx` "hides Edit from a player" fail on `main` too: the
  mocked users and profiles carry no `account_id`/`account`, so the guard
  evaluates `undefined === undefined` → `true`. Fixing `canEditProfile` would
  change edit permissions product-wide and needs its own audit — explicitly
  out of scope here.
- `ProfileMergePanel.tsx` (adjacent identity-merge feature) needed repair in
  the same tree (nested `resolutions` type per its API contract, two syntax
  slips) — its suite passes.
