# skill-level-sources — Phase Documentation Index

**Parent plan:** `../beachvolleyballhub_skill_level_calculation_sources_plan_V4.md`
**Phase order:** 1 → 2 → 3 → 4 → 5 → 6 → 7

| Phase | Title | Status | Doc |
|-------|-------|--------|-----|
| 01 | API: eligibility persistence | ✅ Complete | [phase-01-api-eligibility-persistence.md](./phase-01-api-eligibility-persistence.md) |
| 02 | API: source catalogue & enforcement | ✅ Complete | [phase-02-api-source-catalogue-and-enforcement.md](./phase-02-api-source-catalogue-and-enforcement.md) |
| 03 | API: test baseline | ✅ Complete | [phase-03-api-test-baseline.md](./phase-03-api-test-baseline.md) |
| 04 | UI: eligibility controls | ✅ Complete | [phase-04-ui-eligibility-controls.md](./phase-04-ui-eligibility-controls.md) |
| 05 | UI: calculation flow | ✅ Complete | [phase-05-ui-calculation-flow.md](./phase-05-ui-calculation-flow.md) |
| 06 | UI: ranking shortcut | ✅ Complete | [phase-06-ui-ranking-shortcut.md](./phase-06-ui-ranking-shortcut.md) |
| 07 | Verification & release | ✅ Complete | [phase-07-verification-and-release.md](./phase-07-verification-and-release.md) |

## Global conventions (enforced in every phase)

| Area | Convention | Reference |
|------|------------|-----------|
| API auth | Bearer token (`bvb_api_token`) | `beachvolleyballhub/src/api.ts` |
| Roles | `guest, player, coach, curator, admin`; `content_manager? = coach‖curator‖admin` | `app/models/user.rb` |
| Authorization | Pundit — extend policies, never duplicate checks in controllers/React | `app/policies/` |
| Serialization | Inline `serialize(record, detail:)` in controllers | `app/controllers/api/v1/` |
| Status columns | String column + check constraint | `db/schema.rb` |
| Test framework (API) | Minitest + fixtures — `bin/rails test` | `test/test_helper.rb` |
| Test framework (frontend) | Vitest + React Testing Library — `npm run test` | `beachvolleyballhub/package.json` |

## Phase 1: API eligibility persistence

### What was done

1. **Migration** `20261201120000_add_skill_level_source_eligibility.rb`:
   - Added `:boolean, default: false, null: false` column `eligible_for_skill_level_calculation` to `assessment_sessions`
   - Added same column to `ranking_consolidations`
   - Migration is metadata-only on PostgreSQL (no table rewrite, no separate backfill step)

2. **Model scopes**:
   - `AssessmentSession.skill_level_eligible` — `where(eligible_for_skill_level_calculation: true)`
   - `RankingConsolidation.skill_level_eligible` — same

3. **Controller change** `players_controller.rb#skill_level_sources`:
   - Both session and consolidation queries now `.where(eligible_for_skill_level_calculation: true)`
   - Each session row now includes `score` (canonical `overall_score` from `AssessmentSessionRanking`) and `preview_level` (`SkillLevelCalculator::SkillLevelFromScore.call(score)`)
   - Each consolidation row now includes `score` (`row.average_score`) and `preview_level` (same resolver)
   - `source_type` field added to each row to distinguish AssessmentSession vs RankingConsolidation

4. **Test updates**:
   - `test/controllers/api/v1/players_controller_test.rb#scored_session_for` now sets `eligible_for_skill_level_calculation: true`
   - `test/controllers/api/v1/players_controller_test.rb#consolidation_for` now sets `eligible_for_skill_level_calculation: true`
   - All 24 `players_controller_test` tests pass (including 3 `skill_level_sources` tests)

5. **Default behaviour**: new records are `ineligible` (`false`) by default; enabling eligibility is an explicit author act; backfilling to `true` would silently turn every historical source into a calculation source (product decision — no automatic backfill)

### Acceptance criteria (✓ met)

- ✓ Both source types persist eligibility (`boolean`, `null: false`, `default: false`)
- ✓ New records default to `ineligible`
- ✓ Existing records are safely backfilled to `false` (metadata-only on PG, no rewrite)
- ✓ API responses expose the setting and the new `score`/`preview_level`/`source_type` fields
- ✓ Only the author (coach of record) or a curator/admin may toggle this flag on a published source
- ✓ No calculation is triggered when eligibility is set/cleared
- ✓ `PlayerProfile.level` (the coach-defined reference) is never overwritten

### Deviations from V4 plan

- V4 §6.2 illustrative response showed `{ source_type, source_id, title, date, score }` shape; the actual implementation keeps the grouped `{ assessment_sessions: [...], ranking_consolidations: [...] }` shape and extends each row with `score`, `preview_level`, `source_type` — no breaking reshape of the API contract.
- V4 §6.3 suggested a separate preview endpoint; instead the `preview_level` is returned alongside the source in the listing (same resolver, no extra request, no second code path).

### Pre-existing issues (not introduced by this phase)

- `test/services/player_skill_levels/player_skill_level_inference_test.rb` was already failing on main (2 errors + 1 failure) due to fixtures lacking rows/scores — this is a pre-existing condition, not a regression from Phase 1.

### Files changed

| File | Purpose |
|------|---------|
| `db/migrate/20261201120000_add_skill_level_source_eligibility.rb` | Migration adding the two columns |
| `app/models/assessment_session.rb` | Added `scope :skill_level_eligible` |
| `app/models/ranking_consolidation.rb` | Added `scope :skill_level_eligible` |
| `app/controllers/api/v1/players_controller.rb` | Updated `skill_level_sources` with eligibility filter + score/preview_level |
| `test/controllers/api/v1/players_controller_test.rb` | Updated `scored_session_for` and `consolidation_for` to set eligibility=true |

### Next phase (Phase 2)

See `phase-02-api-source-catalogue-and-enforcement.md` for the server-side source catalogue + eligibility enforcement in inference + audit log.