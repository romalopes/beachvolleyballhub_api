# Phase 3 — API: Test Baseline

**Status:** ✅ Complete
**Parent plan:** `../beachvolleyballhub_skill_level_calculation_sources_plan_V4.md`
**Depends on:** Phases 1–2 complete (eligibility columns, catalogue, inference guard)

## Goal

Give the eligibility feature a green, meaningful backend baseline: new request
tests for the eligibility-only update exception on both source types, plus an
honest record of the tests that fail for reasons that predate this work.

## Decisions

1. **Flag-only PATCH is the narrow door.** A published source refuses every edit
   *except* a body containing the eligibility flag and nothing else — the 422s
   for mixed payloads protect the archival rule (D24), not just the draft rule.
2. **Pre-existing failures are documented, not silently fixed or hidden.**
   Three suites fail on committed `main` the same way with or without this
   phase's changes (verified by stashing the whole working tree and re-running):
   they share one fixture-drift signature and are outside this feature's scope.

## Changes

### 1. `test/controllers/api/v1/assessment_sessions_controller_test.rb` (+5 tests)

- `create accepts the eligibility flag and serializes it` — the create response
  carries `eligible_for_skill_level_calculation: true`.
- `create defaults eligibility to false when omitted` — asserts the response of
  a create without the flag carries `false`.
- `the coach of record may toggle eligibility on a published session with a
  flag-only patch` — on then off, both 200, both persisted.
- `a published session still refuses any edit beyond eligibility` — a mixed
  payload (`name` + flag) gets 422 `Only draft sessions can be modified` and
  the name is unchanged.
- `a coach who is neither the coach of record nor oversight may not toggle
  eligibility` — 403, flag unchanged (`false`).

### 2. `test/controllers/api/v1/ranking_consolidations_controller_test.rb` (+6 tests)

Same matrix for the consolidation resource, plus the two cases its lifecycle
adds:

- `create defaults eligibility to false and accepts an explicit opt-in`
- `the author may toggle eligibility on a published ranking with a flag-only patch`
- `eligibility is the only field a published ranking still accepts` — mixed
  payload 422s, `name` and flag both unchanged.
- `oversight may toggle eligibility on a published ranking` (curator).
- `a coach who did not build the ranking may not toggle its eligibility` (403).
- `a draft ranking still accepts eligibility beside name and notes` —
  normal-path update with the flag works alongside other fields.

### Result

`bin/rails test test/controllers/api/v1/assessment_sessions_controller_test.rb`
→ **33 runs, 89 assertions, 0 failures, 0 errors.**
`bin/rails test test/controllers/api/v1/players_controller_test.rb` (eligibility
listing + inference coverage from Phases 1–2) → included in the 52-run
assessment+players sweep, **0 failures, 0 errors.**
`60 runs, 5 failures` in the consolidations file are the pre-existing fixture
failures below — none of the 6 new tests fail.

## Pre-existing failures (verified identical on committed `main`)

Stash the whole working tree and re-run; these fail the same way:

| Suite | Result on main | Signature |
|-------|---------------|-----------|
| `ranking_consolidations_controller_test.rb` | 54 runs, 5 failures | `assert_equal 0/1, …count` — the committed `test/fixtures/ranking_consolidations.yml` `one:` fixture leaks into count assertions (`test_create_requires_at_least_one_session`, `test_index_lists_consolidations_to_a_training_manager`, …) |
| `ranking_consolidation_builder_test.rb` | 4 failures | same `count` signature at the service layer |
| `player_skill_level_inference_test.rb` | 0 failures, 2 errors | `PlayerSkillLevelInference::Error` raised because fixtures have no rows/scores |

## Acceptance criteria

- ✓ Published + eligible is the only selectable/usable combination, covered by tests on both resources
- ✓ Flag-only PATCH toggles eligibility on a published source (author/oversight → 200)
- ✓ Any other field on a published source → 422, nothing changes
- ✓ Non-author, non-oversight → 403, nothing changes
- ✓ Full Phase 1–2 suite (`players_controller`) still green

## Files changed

| File | Purpose |
|------|---------|
| `test/controllers/api/v1/assessment_sessions_controller_test.rb` | +5 eligibility exception tests |
| `test/controllers/api/v1/ranking_consolidations_controller_test.rb` | +6 eligibility exception tests |

## Next phase (Phase 4)

See `phase-04-ui-eligibility-controls.md` for the frontend controls that call
the exception tested here.
