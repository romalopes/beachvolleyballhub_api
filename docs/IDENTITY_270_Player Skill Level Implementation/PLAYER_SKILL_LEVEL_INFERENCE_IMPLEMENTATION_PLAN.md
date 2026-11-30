# Player Skill Level Inference --- Implementation Plan

**Repository:** `romalopes/beachvolleyballhub_api`  
**Related issue:** [#270 --- Player skill level definition](https://github.com/romalopes/beachvolleyballhub_api/issues/270)  
**Frontend repository:** `romalopes/beachvolleyballhub_frontend`  
**Status:** Proposed implementation plan  
**Primary goal:** Infer a player's skill level from an assessment score or the average score from a published ranking consolidation.

---

## 1. Executive Summary

The original scope should be reduced. BeachVolleyballHub already has assessment scoring and ranking-consolidation functionality. The implementation should reuse those existing calculations rather than introduce a second assessment engine, a complex policy framework, or a multi-step wizard.

The feature should do only four things:

1.  Read a player's score from an eligible, published assessment source.
2.  Convert that score into one of the existing BeachVolleyballHub skill-level labels.
3.  Store the inferred result on the canonical `PlayerProfile`, together with enough source metadata to explain where it came from.
4.  Show the inferred level in the API/frontend and allow an authorized user to calculate or recalculate it from a selected source.

**Two source types are in scope:**

- **Assessment Session:** use the player's existing assessment-session ranking score.
- **Ranking Consolidation:** use the player's existing `RankingConsolidationRow.average_score`.

The implementation must reuse the existing scoring and consolidation logic. It must not create a competing averaging or ranking algorithm.

### Explicitly Out of Scope

- A wizard or multi-step configuration flow.
- A generic skill-level policy engine.
- User-configurable score bands in this first version.
- A new `PlayerAssessment` model.
- A new `PlayerLevel` or `SkillLevel` table unless repository inspection proves one is essential.
- Automatic recalculation after every assessment or consolidation change.
- Replacing the existing coach-entered `PlayerProfile.level`.
- Inferring a level from ranking position alone.
- Rebuilding or replacing `AssessmentSessionRanking` or `RankingConsolidationBuilder`.
- Historical trend charts, level progression workflows, notifications, or appeals.
- A broad redesign of assessment or ranking-consolidation permissions.

--------------------------------------------------------------------------------

## 2. Existing Implementation to Reuse

The implementation agent must inspect the current `main` branch before changing code. The following API files were reviewed when preparing this plan; verify their current contents and names again before implementation.

| Existing Component | Responsibility | How This Feature Should Use It |
|--------------------|----------------|--------------------------------|
| `Assessment` | Stores an assessment and its aggregate `score` | Treat its existing `score` as the canonical assessment score. |
| `AssessmentCategoryScore` | Calculates category scores and updates the parent assessment aggregate score | Do not duplicate its calculation. Respect its incomplete-score behavior. |
| `AssessmentSessionRanking` | Produces the ranking/score data for an assessment session | Reuse its result for the Assessment Session source. |
| `RankingConsolidationBuilder` | Builds a consolidation snapshot from source sessions | Do not replace or bypass it. |
| `RankingConsolidationRow` | Stores per-player session scores, coverage, `average_score`, and rank | Use `average_score` as the consolidation score. |
| `RankingConsolidation` | Manages draft/published/withdrawn consolidation lifecycle | Only a published consolidation is eligible as an official source. |

### Important Existing Behavior

- `Assessment#score` is the canonical aggregate score and uses a 0-100 scale.
- Incomplete assessment category data can result in a `nil` aggregate score. Do not silently calculate a partial score.
- A consolidation row's `average_score` is already calculated from the source-session scores for which the player has coverage. Do not average the scores again.
- A consolidation's rows are a snapshot. Published consolidations represent a frozen result.
- A player who does not have a valid score in a source should not receive an inferred level from that source.
- Profile merges mean that calculations and persistence must target the canonical `PlayerProfile`, not an obsolete/merged profile record.

--------------------------------------------------------------------------------

## 3. Product Decisions and Proposed Defaults

### 3.1 Skill-Level Bands

Use the existing BeachVolleyballHub level labels (already used in `TournamentDivision`):

| Score Range | Inferred Level | Description |
|-------------|----------------|-------------|
| 0-19        | B              | Beginner    |
| 20-34       | BB             | Developing  |
| 35-49       | BBB            | Intermediate |
| 50-64       | A              | Advanced    |
| 65-79       | AA             | Competitive |
| 80-89       | AAA            | High Performance |
| 90-100      | AAAA           | Elite       |

**Requirements:**

- The score input must be numeric and within 0-100.
- Boundaries are inclusive as shown.
- `nil`, blank, non-numeric, negative, or greater-than-100 scores must not produce a level.
- Keep the mapping in one small, well-tested resolver. Do not scatter thresholds across models, controllers, and frontend components.
- If the repository already has an authoritative level list or different approved thresholds, use that source of truth instead of creating a conflicting list. Record the adjustment in the implementation notes.

### 3.2 Source Selection

The user or authorized operator selects one source when calculating a player's inferred level.

Supported source types:

1. A published Assessment Session.
2. A published Ranking Consolidation.

Do not combine an assessment-session score and a consolidation average in one calculation. A consolidation already represents an average across its included sessions.

### 3.3 Persistence

**Recommended fields on `PlayerProfile`:**

| Field | Type | Purpose |
|-------|------|---------|
| `official_skill_level` | string | Inferred level label, e.g. `AA`. |
| `official_skill_level_score` | integer | Score used to infer the level, 0-100. |
| `official_skill_level_source_type` | string | Source type, e.g. `AssessmentSession` or `RankingConsolidation`. |
| `official_skill_level_source_id` | bigint | ID of the selected source record. |
| `official_skill_level_calculated_at` | datetime | When the inferred level was calculated. |

Before adding these fields, inspect existing `PlayerProfile` attributes and conventions. Reuse existing suitable fields if they already represent this exact concept. **Do not overwrite `PlayerProfile.level`**, which remains the existing coach-entered level.

The source metadata should make the result explainable and allow the UI to show which assessment session or consolidation produced it.

### 3.4 Authorization

Recommended initial rule:

- Only the existing authorized administrative roles (Admin, Curator, according to the repository's actual permission model) can initiate or recalculate an official inferred level.
- Follow the existing authorization patterns. Do not introduce a new role or permission framework.
- A user must not be able to calculate a level from a source they are not allowed to access.
- Public/profile readers may see the inferred level only where the existing player-profile visibility rules permit it.

### 3.5 Calculation Timing

Use an explicit action against a selected source. Do not add background recalculation on every assessment edit, session publication, or consolidation publication in this first version. This avoids hidden changes to a player's official inferred level and keeps the source of each result clear.

--------------------------------------------------------------------------------

## 4. Functional Requirements

### FR-1 --- Convert Score to Skill Level

Given a valid score from 0 to 100, return exactly one level using the approved bands.

### FR-2 --- Infer from an Assessment Session

For a selected published Assessment Session:

1. Find the player's canonical profile and corresponding result from the existing `AssessmentSessionRanking` service.
2. Extract the score field actually returned by that service.
3. Validate that the score is present and within the supported range.
4. Resolve the score to a level.
5. Persist the level and source metadata on the canonical `PlayerProfile`.

Do not infer from the player's rank position. Use the score value returned by the existing ranking service.

### FR-3 --- Infer from a Ranking Consolidation

For a selected published Ranking Consolidation:

1. Find the player's row in that consolidation.
2. Read `RankingConsolidationRow.average_score`.
3. Validate that the score is present and within the supported range.
4. Resolve the score to a level.
5. Persist the level and source metadata on the canonical `PlayerProfile`.

Do not recalculate the average from `coach_scores`; the consolidation row already owns that calculation.

### FR-4 --- Handle Missing or Invalid Scores

If the player has no eligible result, the score is `nil`, or the score is invalid:

- Do not write a new level.
- Do not overwrite a previously inferred level with a blank value.
- Return a clear, actionable error explaining that the selected source has no valid score for this player.
- Do not fall back silently to another source.

### FR-5 --- Preserve Profile Merge Behavior

All reads and writes must resolve the player to the canonical `PlayerProfile` using the repository's established merge/canonicalization behavior.

If a source references a profile that has since been merged:

- Resolve it to the canonical profile where the existing domain rules allow it.
- Avoid creating a second inferred result on an obsolete profile.
- Add regression tests for the relevant merge behavior.

### FR-6 --- Display the Inferred Level

The API should expose the inferred level and its score/source metadata through the existing player-profile response conventions.

The frontend should distinguish:

- Existing coach-entered level (`level`).
- Inferred/official level (`official_skill_level`).

Do not relabel the existing coach-entered field or silently replace it.

### FR-7 --- Recalculate from Another Source

An authorized user can select a different eligible source and calculate again. The new result replaces the current inferred result and updates its source metadata.

The action should be explicit and auditable through existing application conventions. Do not add a new audit subsystem.

--------------------------------------------------------------------------------

## 5. API and Service Design

### 5.1 Score Resolver

A small plain Ruby service or domain object:

```ruby
class SkillLevelFromScore
  # Accept a score, validate it, return the mapped level.
end
```

Responsibilities:

- Accept one score.
- Validate the score.
- Return the mapped level.
- Have no database dependency.
- Have no knowledge of assessment sessions, consolidations, users, or permissions.

Conceptual interface:

```ruby
SkillLevelFromScore.call(score)
# => "AA"
```

Invalid input should return the repository's established error/result pattern or raise a narrowly defined domain error. Do not invent a second result-object convention if the codebase already has one.

### 5.2 Inference Service

A single orchestration service:

```ruby
class PlayerSkillLevelInference
  # Accept a canonical player profile and one supported source.
  # Confirm the source is eligible/published.
  # Extract the score using the correct existing source implementation.
  # Resolve the score through SkillLevelFromScore.
  # Persist the result and source metadata atomically.
  # Return a clear success or failure result.
end
```

Conceptual input:

```ruby
PlayerSkillLevelInference.call(
  player_profile: player_profile,
  source: published_assessment_session
)
```

or:

```ruby
PlayerSkillLevelInference.call(
  player_profile: player_profile,
  source: published_ranking_consolidation
)
```

The exact interface should match local service conventions.

### 5.3 Controller/API Action

Add the smallest API action consistent with the existing player-profile and ranking-consolidation routes.

The request should identify:

- Player profile.
- Source type.
- Source ID.

The server must load and authorize the source. Do not trust a client-provided score or level.

Return:

- Inferred level.
- Score used.
- Source type and source ID.
- Calculation timestamp.

Use the API's established response envelope and error format.

### 5.4 Frontend

Add a simple action to the existing authorized player/profile workflow:

- Select source type.
- Select an eligible published source.
- Trigger inference.
- Display the inferred level and score.
- Display the source used and calculation date.
- Show a useful error when the player has no score in that source.

Avoid a wizard. A small form, dialog, or inline action is sufficient. Reuse existing source selectors and UI components where practical.

--------------------------------------------------------------------------------

## 6. Implementation Phases

### Phase 0 --- Verify Repository and Agree the Smallest Design

**Goal:** Confirm the current code and identify the narrowest integration points before implementation.

### Tasks

1.  Fetch the latest `main` branch for both API and frontend repositories.
2.  Read issue #270 and its comments.
3.  Inspect the current:
    - `PlayerProfile` model and migration history.
    - Profile merge/canonicalization implementation.
    - `Assessment` model and score calculation.
    - `AssessmentSessionRanking` service and its exact return structure.
    - Assessment Session publication/status rules.
    - `RankingConsolidation` model and publication lifecycle.
    - `RankingConsolidationRow` associations and score fields.
    - Existing API routes/controllers for player profiles, assessment sessions, and ranking consolidations.
    - Authorization policies/permissions.
    - Frontend player profile screens and API client conventions.
2.  Confirm whether the proposed skill-level labels and thresholds already exist in the repository or issue discussion.
3.  Confirm whether any of the proposed persistence fields already exist.
4.  Produce a short implementation map with exact files to change.

### Acceptance Criteria

- The exact score field from `AssessmentSessionRanking` is identified.
- The exact publication/eligibility checks for both source types are identified.
- Canonical profile resolution is understood.
- Existing `PlayerProfile.level` is confirmed and protected.
- No duplicate scoring or consolidation calculation is proposed.
- The implementation map identifies the minimum files and tests.

### AI Prompt --- Phase 0

```text
You are working on BeachVolleyballHub.

Repositories:
- API: https://github.com/romalopes/beachvolleyballhub_api
- Frontend: https://github.com/romalopes/beachvolleyballhub_frontend
- Related issue: https://github.com/romalopes/beachvolleyballhub_api/issues/270

Task: inspect the current implementation and prepare a minimal technical implementation map for inferring a player's skill level from either:
1. A published Assessment Session score.
2. A published Ranking Consolidation row's average_score.

Important existing concepts to verify:
- Assessment#score is expected to be the canonical 0-100 assessment score.
- AssessmentSessionRanking already calculates assessment-session ranking data.
- RankingConsolidationBuilder already builds consolidation snapshots.
- RankingConsolidationRow already stores average_score.
- PlayerProfile.level is the existing coach-entered level and must not be overwritten.
- Player profiles can be merged; all writes must target the canonical profile.

Inspect the actual current code. Do not assume class names, routes, fields, or response structures from this prompt. Identify exact implementations and line/file locations.

Deliver:
1. A concise description of the current assessment scoring flow.
2. The exact AssessmentSessionRanking return structure and how to retrieve a player's score.
3. The exact published/eligible status rules for an Assessment Session and a Ranking Consolidation.
4. How a consolidation row is found for a canonical player and how average_score is calculated.
5. How PlayerProfile canonicalization works after profile merges.
6. Existing authorization and API patterns to reuse.
7. Existing frontend screen/API patterns to reuse.
8. Whether the proposed persistence fields already exist.
9. A minimal file-by-file implementation plan.
10. Any discrepancies between this prompt, issue #270, and the code.

Do not modify files or implement anything in this phase. Do not introduce a wizard, policy engine, new assessment model, or duplicate averaging logic. Stop and report blockers rather than guessing.
```

--------------------------------------------------------------------------------

### Phase 1 --- Implement and Test Score-to-Level Mapping

**Goal:** Create one small, deterministic mapping from a numeric score to a skill-level label.

### Tasks

1. Confirm the authoritative labels and score boundaries.
2. Implement the resolver using the repository's service conventions.
3. Validate `nil`, non-numeric, below-range, and above-range inputs.
4. Add unit tests for every boundary and invalid input.
5. Keep the resolver independent from Active Record and assessment models.

### Acceptance Criteria

- Every valid score maps to exactly one level.
- Boundary values map correctly.
- Invalid scores never produce a level.
- The resolver has no database dependency.
- There is only one implementation of the score-band mapping.

### AI Prompt -- Phase 1

```text
Implement Phase 1 only: a small score-to-skill-level resolver in the BeachVolleyballHub API.

First inspect the repository's current service and test conventions. Reuse them.

Proposed mapping, subject to confirmation against the repository's authoritative level definitions:

- 0-19: B
- 20-34: BB
- 35-49: BBB
- 50-64: A
- 65-79: AA
- 80-89: AAA
- 90-100: AAAA

Requirements:
1. Accept a numeric score from 0 through 100.
2. Return the corresponding level label.
3. Reject nil, blank, non-numeric, negative, and greater-than-100 inputs using the project's established error/result convention.
4. Keep all boundaries in one place.
5. Do not access the database.
7. Add focused unit tests for every boundary:
   0, 19, 20, 34, 35, 49, 50, 64, 65, 79, 80, 89, 90, 100.
8. Add tests for invalid values.

If the repository already defines different authoritative labels or thresholds, do not silently create a conflict. Report the discrepancy and use the existing source of truth.

Run the relevant tests and report changed files and results. Stop after Phase 1.
```

--------------------------------------------------------------------------------

### Phase 2 -- Persist Inferred Level on PlayerProfile

**Goal:** Store the inferred result and its source on the canonical player profile without changing the existing coach-entered level.

### Tasks

1. Reinspect `PlayerProfile` and its migrations.
2. Reuse existing fields if they already represent this exact information.
3. Otherwise add the minimum fields:
   - `official_skill_level`
   - `official_skill_level_score`
   - `official_skill_level_source_type`
   `official_skill_level_source_id`
   `official_skill_level_calculated_at`
4. Add appropriate validations and/or database constraints.
5. Ensure source type is restricted to the two supported source types.
6. Ensure persistence occurs on the canonical profile.
7. Add model and migration tests as appropriate.

### Acceptance Criteria

- Existing `PlayerProfile.level` remains unchanged.
- Inferred level and score are stored separately.
- Source type, source ID, and timestamp are persisted together.
- Invalid level/score combinations cannot be persisted.
- No second profile-level table is introduced.
- Merge/canonicalization behavior is covered by tests.

### AI Prompt -- Phase 2

```text
Implement Phase 2 only: persist the inferred skill level on PlayerProfile.

Before changing anything, inspect PlayerProfile, its migrations, profile merge/canonicalization code, and model test conventions.

Requirements:
1. Preserve the existing PlayerProfile.level field exactly as it is. It is coach-entered and must not be overwritten or repurposed.
2. Check whether equivalent inferred-level fields already exist. Reuse them if appropriate.
3. If no equivalent fields exist, add the smallest suitable set:
   - official_skill_level
   - official_skill_level_score
   - official_skill_level_source_type
   - official_skill_level_source_id
   - official_skill_level_calculated_at
4. Store the score as an integer on the existing 0-100 scale if that matches current score precision and conventions. If the source uses meaningful decimal precision, explain and preserve that precision instead of silently rounding.
5. Restrict source_type to the two supported sources: AssessmentSession and RankingConsolidation, following the project's naming conventions.
6. Add validations and database constraints where consistent with existing practices.
7. Ensure the fields represent one coherent calculation result. Avoid partially updated metadata.
8. Ensure the fields represent one coherent calculation result. Avoid partially updated metadata.
8. Ensure the fields represent one coherent calculation result. Avoid partially updated metadata.
8. Ensure the fields represent one coherent calculation result. Avoid partially updated metadata.
8. Ensure the fields represent one coherent calculation result. Avoid partially updated metadata.
8. Ensure the fields represent one coherent calculation result. Avoid partially updated metadata.
8. Ensure the fields represent one coherent calculation result. Avoid partially updated metadata.
8. Ensure the fields represent one coherent calculation result. Avoid partially updated metadata.
8. Ensure the fields represent one coherent calculation result. Avoid partially updated metadata.
8. Ensure the fields represent one coherent calculation result. Avoid partially updated metadata.
8. Ensure the fields represent one coherent calculation result. Avoid partially updated metadata.
8. All updates must target the canonical PlayerProfile according to the existing merge behavior.
9. Add tests proving that the existing level field is not changed and that merged/obsolete profiles do not receive a separate inferred result.

Do not add controllers, endpoints, frontend changes, a new SkillLevel table, or a generic policy engine in this phase.

Run relevant tests and report changed files, migration details, and results. Stop after Phase 2.
```

--------------------------------------------------------------------------------

### Phase 3 -- Implement Inference from the Two Existing Source Types

**Goal:** Orchestrate source lookup, score extraction, level resolution, and persistence.

### Tasks

1. Implement one small inference service.
2. Support a published Assessment Session:
   - Use `AssessmentSessionRanking`.
   - Extract the player's score from its actual return structure.
3. Support a published Ranking Consolidation:
   - Find the player's row.
   - Use `average_score` directly.
4. Verify source publication/eligibility.
5. Resolve the canonical `PlayerProfile` before persistence.
6. Persist the score, level, source metadata, and timestamp atomically.
7. Return clear errors for unsupported, unpublished, missing, or invalid sources.
8. Add service tests for both paths and failure cases.

### Acceptance Criteria

- Both source types work.
- Assessment Session score comes from the existing ranking service.
- Consolidation score comes directly from `average_score`.
- No new averaging algorithm exists.
- Draft/withdrawn/ineligible sources are rejected.
- Missing scores do not erase a previous inferred level.
- Persistence is atomic.
- Canonical profile behavior is tested.

### AI Prompt -- Phase 3

```text
Implement Phase 3 only: the player skill-level inference service.

Use the score resolver from Phase 1 and PlayerProfile persistence from Phase 2.

Supported inputs:
1. A published Assessment Session.
2. A published Ranking Consolidation.

Assessment Session path:
- Use the existing AssessmentSessionRanking service.
- Inspect its actual return value and identify the correct player entry and score field.
- Use the score, not the player's rank position.
- Do not reimplement assessment scoring.

Ranking Consolidation path:
- Find the existing RankingConsolidationRow for the player's canonical profile.
- Use row.average_score directly.
- Do not recalculate an average from coach_scores or source sessions.
- Do not use rank as a substitute for average_score.

Common requirements:
1. Reject unsupported source types.
2. Reject sources that are not published/eligible according to existing domain rules.
3. Resolve the player to the canonical PlayerProfile before looking up or persisting the result.
4. If there is no player result, the score is nil, or the score is invalid, return a clear failure.
5. A failed calculation must not clear or partially overwrite an existing inferred result.
6. Persist level, score, source type, source ID, and calculated_at atomically.
7. Use existing service/result/error conventions.
8. Keep the implementation small and explicit for the two source types. Do not introduce a generic plugin architecture or configurable policy framework.

Add tests for:
- Successful inference from a published Assessment Session.
- Successful inference from a published Ranking Consolidation.
- Correct use of average_score without recalculating it.
- Missing player result.
- Nil/invalid score.
- Draft or withdrawn/ineligible source.
- Unsupported source type.
- Recalculation from a different eligible source updates all metadata.
- Failed recalculation preserves the previous successful result.
- Canonical profile behavior after a merge.

Do not add API controllers or frontend changes in this phase.

Run relevant tests and report changed files and results. Stop after Phase 3.
```

--------------------------------------------------------------------------------

### Phase 4 -- Expose the API and Add a Simple Frontend Action

**Goal:** Allow an authorized user to select a source, calculate the inferred level, and view the result.

### API Tasks

1. Add the smallest endpoint/action that fits existing API conventions.
2. Accept source type and source ID; identify the player through the established route or request structure.
3. Load the source on the server.
4. Authorize the user against the player and source.
5. Never accept a client-supplied score or level as authoritative input.
6. Call the inference service.
7. Return the inferred level, score, source metadata, and timestamp.
8. Follow existing API response and error formats.

### Frontend Tasks

1. Show the inferred level separately from the existing coach-entered level.
2. Show the score used.
3. Show the source name/type and calculation date.
4. Add a simple authorized action to select a published source and calculate/recalculate.
5. Display loading, success, and error states.
7. Reuse existing components, API clients, and permission checks.
7. Do not build a wizard.

### Acceptance Criteria

- Unauthorized users cannot trigger inference.
- The server independently loads and validates the source.
- The UI clearly distinguishes coach-entered and inferred levels.
- A user can calculate from either supported source.
- The result and its source are visible.
- Errors are understandable and do not expose internal exception details.

### AI Prompt -- Phase 4

```text
Implement Phase 4 only: API endpoint and minimal frontend workflow for player skill-level inference.

Repositories:
- API: romalopes/beachvolleyballhub_api
- Frontend: romalopes/beachvolleyballhub_frontend

First inspect existing routes, controllers, serializers, authorization, API clients, player profile screens, and UI conventions. Reuse them.

API requirements:
1. Add the smallest endpoint/action consistent with current API conventions.
2. The request identifies the player and one source:
   - AssessmentSession + source ID, or
   - RankingConsolidation + source ID.
3. Load the source server-side. Never trust a client-provided score or level.
4. Authorize the user using existing role/policy rules. Use the current authorized administrative roles (verify exact roles in code; do not invent new roles).
5. Ensure the user is authorized to access the player and selected source.
6. Call the Phase 3 inference service.
7. Return the inferred level, score, source type, source ID, and calculated_at using the existing response format.
8. Use existing API error conventions for missing, unpublished, invalid, or unauthorized sources.

Frontend requirements:
1. Display the inferred skill level separately from the existing coach-entered PlayerProfile.level.
2. Display the score used and the source/date.
3. Add a simple action for an authorized user to choose a published Assessment Session or Ranking Consolidation and calculate/recalculate.
4. Reuse existing selectors, dialogs/forms, API clients, and permission helpers where possible.
6. Show loading, success, and actionable error states.
6. Do not create a wizard or multi-step flow.
7. Do not allow the frontend to calculate or submit the official score itself.

Add API request/controller tests and frontend tests consistent with repository conventions. Verify unauthorized access and source eligibility.

Run relevant backend and frontend tests, lint, and type checks. Report changed files and results. Stop after Phase 4.
```

--------------------------------------------------------------------------------

### Phase 5 -- Integration, Regression Testing, and Release

**Goal:** Verify the feature end-to-end and ensure it does not affect existing assessments, consolidations, profiles, or merge behavior.

### Tasks

1. Run the relevant API test suite.
2. Run frontend tests, lint, and type checks.
3. Verify database migration up/down behavior where supported.
4. Test the complete workflow in a development/staging environment:
   - Published Assessment Session to infer level.
   - Published Ranking Consolidation to infer level.
   - Recalculate from another source.
   - Missing score to clear error, previous result preserved.
   - Unauthorized user to denied.
   - Merged profile to canonical profile updated.
5. Confirm existing coach-entered `PlayerProfile.level` is unchanged.
6. Review API documentation and issue #270.
7. Prepare a concise release note and deployment checklist.

### Acceptance Criteria

- All relevant tests pass.
- No existing assessment or consolidation behavior regresses.
- Existing coach-entered levels remain intact.
- Both inference paths work with published sources.
- Authorization is enforced server-side.
- No duplicate scoring/averaging implementation exists.
- The stored source metadata accurately explains the inferred result.

### AI Prompt -- Phase 5

```text
Complete Phase 5: integration review and regression testing for the simplified player skill-level inference feature.

Review all changes from Phases 1-4 in both BeachVolleyballHub repositories.

Verify:
1. Score-to-level mapping and every boundary.
2. Inference from a published Assessment Session using AssessmentSessionRanking's score.
3. Inference from a published Ranking Consolidation using RankingConsolidationRow.average_score.
4. Draft/withdrawn/ineligible source rejection.
5. Missing and invalid score handling.
6. Previous successful result is preserved after a failed recalculation.
7. Recalculation from a different valid source updates all result metadata.
8. Canonical PlayerProfile behavior after profile merges.
9. Existing PlayerProfile.level remains unchanged.
10. API authorization and source access checks.
11. Frontend display clearly distinguishes coach-entered and inferred levels.
12. No duplicate averaging, ranking, or assessment-scoring algorithm was introduced.

Run the relevant backend and frontend test suites, lint, type checks, and migration checks. Fix issues caused by this feature only; do not expand scope into unrelated refactors.

Review for:
- N+1 queries.
- Missing database indexes or constraints where needed.
- Inconsistent source type names.
- Stale frontend types/API response definitions.
- Error responses that expose internal details.
- Any accidental use of rank instead of score.

Update relevant documentation and issue #270 with:
- What was implemented.
- The score bands used.
- Supported source types.
- Authorization behavior.
- Any known limitations.

Deliver a final report with:
- Changed files grouped by repository.
- Migrations added.
- Tests and commands executed, with results.
- Manual verification steps.
- Deployment considerations.
- Any remaining blockers.

Do not add automatic recalculation, a wizard, a policy engine, or unrelated enhancements.
```

--------------------------------------------------------------------------------

## 7. Suggested Manual Acceptance Test

| Scenario | Expected Result |
|----------|-----------------|
| Published Assessment Session has score 64 | Inferred level is A. |
| Published Assessment Session has score 65 | Inferred level is AA. |
| Published consolidation row has `average_score` 79 | Inferred level is AA. |
| Published consolidation row has `average_score` 80 | Inferred level is AAA. |
| Player has no result in selected source | Clear error; existing inferred result remains unchanged. |
| Selected source is draft or withdrawn | Calculation is rejected. |
| User lacks permission | Request is rejected. |
| Player profile has been merged | Canonical profile receives the result. |
| Existing `PlayerProfile.level` is set | Its value remains unchanged. |
| User recalculates from another eligible source | Level, score, source metadata, and timestamp all update together. |

--------------------------------------------------------------------------------

## 8. Recommended Implementation Order

| Order | Phase | Main Output |
|-------|-------|-------------|
| 0 | Repository verification | Confirmed implementation map and decisions |
| 1 | Score resolver | Tested score-to-level mapping |
| 2 | PlayerProfile persistence | Separate inferred-level fields |
| 3 | Inference service | Assessment Session and consolidation support |
| 4 | API and frontend | Authorized calculate/recalculate workflow |
| 5 | Integration and release | Regression coverage and release readiness |

### Scope Guardrails

The implementation is complete when an authorized user can select a published assessment source, calculate a player's inferred level from its existing score, and see the result and its source on the player profile.

Do not expand the task into a general player-rating platform. The existing assessment and ranking-consolidation systems already provide the inputs; this feature should connect those inputs to a simple, explainable skill-level result.
