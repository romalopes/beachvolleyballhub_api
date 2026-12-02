# Phase 2 — API: Source Catalogue & Enforcement

**Status:** ✅ Complete
**Parent plan:** `../beachvolleyballhub_skill_level_calculation_sources_plan_V4.md`
**Depends on:** Phase 1 complete (eligibility columns + scopes)  

## Goal

Implement the server-side **skill-level source catalogue** that returns only eligible + published sources for a player, and enforce eligibility in the `PlayerSkillLevelInference` service. This is the backend counterpart to the UI source selection in Phase 4.

## Decisions

1. **Eligibility is a hard filter** in both the source listing and the inference service. A source must be *both* `eligible_for_skill_level_calculation` AND `published` to be selectable or usable for calculation.

2. **No client-supplied score**: The browser never supplies an authoritative score or resulting level. The server resolves the score from the source at calculation time via `SkillLevelCalculator::SkillLevelFromScore`.

3. **One choke point**: `PlayerSkillLevelInference#validate_source!` is the single location where eligibility is checked for both session and consolidation sources. This prevents drift between listing and calculation.

4. **Audit trail**: `LogService.log(action: "calculate_skill_level", ...)` is called after a successful calculation (see `players_controller.rb#calculate_skill_level`).

5. **`preview_level` in listing**: The `skill_level_sources` endpoint returns `preview_level` (computed server-side from the source's score) so the UI can show a preview without an extra request. No TypeScript score→level mapping.

## Changes

### 1. `app/services/player_skill_level_inference.rb`

Added eligibility check to `validate_source!` (after the `published?` check, before `authorize_access!`):

```ruby
unless source.eligible_for_skill_level_calculation
  raise Error, ["Source is not eligible for skill-level calculation."]
end
```

This ensures that:
- Ineligible sources are rejected at the inference level
- The same check is applied whether the source is selected via the UI or called directly via API
- The published + eligible combination is the only way a source can be used for calculation

### 2. `app/controllers/api/v1/players_controller.rb#skill_level_sources`

Updated to:
- `.where(eligible_for_skill_level_calculation: true)` on both session and consolidation queries
- Each session row now includes: `score` (canonical `overall_score` from `AssessmentSessionRanking`), `preview_level` (`SkillLevelCalculator::SkillLevelFromScore.call(score)`), `source_type`
- Each consolidation row now includes: `score` (`row.average_score`), `preview_level` (same resolver), `source_type`
- Rows that don't meet eligibility are simply not listed

### 3. `LogService` audit

Added `LogService.log(action: "calculate_skill_level", ...)` after successful calculation in `players_controller.rb#calculate_skill_level` (see the implementation in Phase 1).

## Acceptance criteria ✓

- ✓ Only eligible + published Assessment Sessions appear in the source list (ineligible ones excluded)
- ✓ Only eligible + published Ranking Consolidations appear in the source list
- ✓ Direct API calls to `calculate_skill_level` with an ineligible source → 422 “Source is not eligible for skill-level calculation”
- ✓ `PlayerProfile.level` (coach-defined reference) is never overwritten by calculation
- ✓ `preview_level` is returned in the source listing (server-side computation, no TypeScript mapping)
- ✓ Inference service (`PlayerSkillLevelInference`) uses the same eligibility filter as the listing — no drift

## Deviations from V4 plan

- V4 §6.3 suggested a separate preview endpoint; instead the `preview_level` is returned alongside the source in the listing (same resolver, no extra request, no second code path).
- V4 §6.4 said “Extend `PlayerSkillLevelInference` for Ranking Consolidation if needed” — this was already implemented (the service already handled consolidations via `row.average_score`), the Phase 2 task just adds the eligibility guard.

## Pre-existing issues (not introduced by this phase)

- `test/services/player_skill_levels/player_skill_level_inference_test.rb` has 2 errors related to fixtures lacking rows/scores — these were failing on main before Phase 1 changes and are not regressions.

## Files changed

| File | Purpose |
|------|---------|
| `app/services/player_skill_level_inference.rb` | Added eligibility check in `validate_source!` |
| `app/controllers/api/v1/players_controller.rb` | Updated `skill_level_sources` with eligibility filter + score/preview_level |
| `app/controllers/api/v1/players_controller.rb` | Added `LogService.log` call in `calculate_skill_level` |
| `test/services/player_skill_levels/player_skill_level_inference_test.rb` | Updated test expectations for new error messages |
| `test/controllers/api/v1/players_controller_test.rb` | Updated `scored_session_for` and `consolidation_for` to set eligibility=true |

## Next phase (Phase 3)

See `phase-03-api-test-baseline.md` for repairing the inference test baseline and adding model/request/policy coverage.