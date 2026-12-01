# BeachVolleyballHub --- Skill Level Calculation Sources

## Detailed implementation plan, phases, and AI prompts

**Repositories** - API: `romalopes/beachvolleyballhub_api` - Frontend:
`romalopes/beachvolleyballhub_frontend`

**Purpose:** Let coaches mark Assessment Sessions and Ranking
Consolidations as eligible sources for skill-level calculation, then
explicitly select one source when calculating a player's skill level.

**Implementation note:** This plan reflects the decisions agreed in the
conversation and previously inspected architecture. Before coding, the
AI agent must inspect the current repositories and reconcile exact class
names, endpoints, payloads, and existing persistence with the live code.
Existing code is authoritative for implementation details; the product
decisions below are authoritative for behaviour.

------------------------------------------------------------------------

# 1. Confirmed product decisions

1.  When creating or editing an Assessment Session, a coach can decide
    whether it is eligible for skill-level calculation.
2.  The same setting is available when creating or editing a Ranking
    Consolidation.
3.  Eligibility is a source-level setting. Enabling it does not
    calculate or update any player's skill level.
4.  Only published sources can be used.
5.  A source must be both eligible and published to appear in
    calculation source selection.
6.  The Player Profile is the primary place to select a source and
    calculate a player's skill level.
7.  The coach selects exactly one source, reviews the player's score and
    calculated-level preview, and explicitly confirms the calculation.
8.  The Assessment Session Ranking tab may provide a shortcut to the
    same calculation flow, with the current session preselected.
9.  If multiple sources are eligible, the coach chooses which one to
    use. The system must not silently select the latest source or
    combine scores.
10. The calculated skill level and source information are saved using
    the existing calculated-skill-level implementation.
11. The existing coach-defined `PlayerProfile.level` is a reference
    value and must never be overwritten.
12. The defined/reference level and calculated skill level are already
    separate. Do not add a duplicate calculated-level field.
13. Do not calculate automatically when scores are saved, a
    consolidation is created, or a source is published.
14. Do not introduce provisional levels, provisional status,
    stale-result tracking, or another calculation lifecycle.
15. Reuse the existing `PlayerSkillLevelInference` service,
    `SkillLevelFromScore` resolver, source-listing/calculation
    endpoints, and calculated-level persistence wherever practical.

# 2. Goals and non-goals

## 2.1 Goals

-   Let coaches explicitly designate eligible sources.
-   Support Assessment Session scores and Ranking Consolidation average
    scores.
-   Show only eligible, published, authorised sources with a valid score
    for the player.
-   Make the score and resulting level transparent before confirmation.
-   Keep calculation behaviour consistent across the Player Profile and
    Ranking shortcut.
-   Preserve the existing distinction between the coach-defined
    reference level and calculated level.
-   Keep the implementation small and aligned with the Rails API and
    React/Vite frontend.

## 2.2 Non-goals

Do not: - Calculate automatically after saving assessment scores. -
Automatically update a calculated level when a source is edited,
published, withdrawn, or newly marked eligible. - Automatically choose
the newest or highest-scoring source. - Average scores across different
sources. - Introduce provisional skill levels. - Replace or modify the
coach-defined `PlayerProfile.level`. - Change the score-to-level
thresholds. - Rework assessment scoring or consolidation algorithms
unless a verified defect blocks this feature. - Add a global
preferred-source setting. - Add a new calculated-level history model if
the current implementation already records the necessary source and
result.

# 3. Existing implementation to inspect and reuse

Previously inspected API areas include the following. Verify current
paths, signatures, associations, and behaviour before changing code:

-   `app/services/player_skill_level_inference.rb`
-   `app/services/skill_level_calculator/skill_level_from_score.rb`
-   `app/services/assessment_session_ranking.rb`
-   `app/models/assessment_session.rb`
-   `app/models/assessment.rb`
-   `app/models/ranking_consolidation.rb`
-   `app/models/ranking_consolidation_row.rb`
-   `app/services/ranking_consolidation_builder.rb`
-   `app/controllers/api/v1/players_controller.rb`
-   `app/controllers/api/v1/ranking_consolidations_controller.rb`
-   `config/routes.rb`

Previously observed behaviour to verify: - `Assessment#score` is the
canonical overall score on a 0--100 scale. - Session ranking exposes
each player's overall score. - Incomplete assessments can have a `nil`
aggregate; they must not be used. - Ranking Consolidation rows already
store `average_score`; use that authoritative value rather than
recalculating it in React. - Ranking Consolidations have lifecycle
statuses such as draft, published, and withdrawn. - Existing inference
logic requires a published Assessment Session. - Existing player
endpoints include skill-level calculation and source listing actions. -
Existing inference service and score resolver should remain the single
calculation path.

Previously inspected frontend areas include: -
`src/pages/AssessmentSessionDetail.tsx` -
`src/components/assessments/SessionRankingTable.tsx` -
`src/pages/PlayerDetail.tsx` - `src/pages/CalculateSkillLevelPage.tsx`

Verify the current structure of these components and the create/edit
forms for both source types. In particular, determine whether
`CalculateSkillLevelPage.tsx` is route-specific and whether its
selection/preview logic can be extracted into a reusable component or
hook.

# 4. Domain and behaviour specification

## 4.1 Source eligibility setting

Add a boolean setting to each source type only if an equivalent field
does not already exist.

Suggested semantic name:

`eligible_for_skill_level_calculation`

Follow the repository's naming conventions if they differ. Do not create
a duplicate attribute.

**Default:** false for newly created sources. Existing records should be
safely backfilled to false unless repository conventions or a documented
existing product decision require another value.

Meaning:

> This published source may be selected by an authorised user when
> calculating a player's skill level.

It does not mean calculate now, calculate every player, make this the
default source, or overwrite any player's calculated level.

## 4.2 Assessment Session eligibility

An Assessment Session can be selected only if: 1. Eligibility is
enabled. 2. The session is published under the existing lifecycle. 3.
The target player has an assessment in the session. 4. The assessment
has a valid, complete, non-null overall score. 5. The current user is
authorised to view the source and calculate the player's level.

Use the canonical `Assessment#score` or existing authoritative ranking
score. Do not recalculate the score in the browser, use partial category
scores, or treat a missing score as zero.

## 4.3 Ranking Consolidation eligibility

A Ranking Consolidation can be selected only if: 1. Eligibility is
enabled. 2. The consolidation is published. 3. The target player has a
row in the consolidation. 4. The row has a valid, non-null
`average_score`. 5. The current user is authorised to view the
consolidation and calculate the player's level.

Use the stored `average_score`. Do not reconstruct it from source
sessions or substitute an individual session score. Preserve the
consolidation's snapshot semantics.

## 4.4 Explicit source selection and calculation

The workflow must: 1. Load eligible, published sources for the target
player. 2. Distinguish Assessment Sessions from Ranking Consolidations.
3. Display source title/name, relevant date or season, and the player's
score. 4. Require selection of exactly one source. 5. Show a preview
using the same server-side score-to-level resolver used for persistence.
6. Require explicit confirmation. 7. Submit the selected source to the
existing calculation endpoint/service. 8. Persist the calculated skill
level and source information through the existing mechanism. 9. Refresh
the Player Profile and calculation history/source display.

If there are no sources, show a useful empty state explaining that a
published source must be marked eligible and must contain a valid score
for that player.

The backend is authoritative for eligibility, publication, access,
player membership, and score. Never trust a score or calculated level
supplied by the browser.

## 4.5 What happens when a source changes

A calculation is a recorded decision based on the source at the time of
calculation.

-   Disabling eligibility removes the source from future selection.
-   Disabling eligibility does not erase or silently recalculate
    existing player results.
-   Editing or publishing another source does not automatically change
    existing results.
-   Withdrawing a source prevents new calculations from using it.
-   Existing calculation history should remain auditable and retain the
    original source reference/details.
-   Recalculating from another source requires another explicit user
    action.

Inspect existing deletion/withdrawal behaviour to ensure historical
calculation records are not accidentally orphaned. Do not broaden
deletion-policy changes unnecessarily.

# 5. User experience

## 5.1 Assessment Session create/edit

Add a setting under a clear section such as **Skill Level Calculation**:

Checkbox label:
`Make this session available as a skill-level calculation source`

Helper text:
`When enabled, this published session can be selected when calculating a player's skill level. This setting does not calculate or update any player's level.`

Requirements: - Default unchecked for new sessions. - Show persisted
value when editing. - Save through existing create/update APIs. - Only
users already authorised to edit session settings can change it. - Users
who can only enter scores must not gain this permission accidentally. -
Changing the setting must not trigger a calculation.

## 5.2 Ranking Consolidation create/edit

Add the equivalent setting:

Checkbox label:
`Make this consolidation available as a skill-level calculation source`

Helper text:
`When enabled, this published consolidation can be selected when calculating a player's skill level. This setting does not calculate or update any player's level.`

Requirements: - Default unchecked for new consolidations. - Show
persisted value when editing. - Preserve it through draft edits and
publication. - Use existing consolidation permissions. - No calculation
is triggered by changing the setting.

## 5.3 Player Profile calculation flow

The Player Profile is the primary entry point.

-   Keep the existing calculated skill-level display.
-   Keep the coach-defined/reference level visibly and semantically
    separate.
-   Provide `Calculate skill level` or `Recalculate skill level`.
-   Reuse the existing calculation page or extract a reusable
    calculation panel.
-   List eligible, published sources with valid scores for this player.
-   Group/label source types: Assessment Sessions and Ranking
    Consolidations.
-   Display source title, date/season, and player score.
-   Allow exactly one source selection.
-   Show the resulting level preview.
-   Require confirmation before saving.
-   On success, refresh the calculated level and source/history
    information.
-   Provide loading, empty, error, and success states.

Avoid a multi-step wizard. A simple select → preview → confirm flow is
enough.

## 5.4 Assessment Session Ranking shortcut

Optionally add a per-player `Calculate skill level` action to the
Ranking tab.

-   Show only if the session is published and eligible.
-   Show only for a player with a valid complete score.
-   Respect permissions.
-   Open the same reusable calculation flow with the current session and
    player preselected.
-   Still show the score and preview and require confirmation.
-   Use the same API and persistence path.
-   If this shortcut requires disproportionate refactoring, deliver the
    Player Profile flow first and defer the shortcut.

## 5.5 Terminology

Use consistent language: - `Eligible for skill-level calculation` for
the source setting. - `Calculation source` for the selected
session/consolidation. - `Calculated skill level` for the derived
value. - Existing established label for the coach-entered reference
value.

Do not introduce "provisional". Avoid calling a source "official" unless
that is already established product terminology.

# 6. API and data implementation

## 6.1 Schema

Inspect schema and models first. If no equivalent attribute exists, add
a boolean column to Assessment Sessions and Ranking Consolidations.

Suggested column: `eligible_for_skill_level_calculation`

Requirements: - `null: false` - default `false` - safe
migration/backfill - strong parameter support - serializer/API response
support - create/update request support

Do not add duplicate fields.

## 6.2 Source listing endpoint

Extend the existing player skill-level source listing endpoint.

Return only sources that are eligible, published, authorised, associated
with the target player, and have a valid score.

The response should identify source type and stable source ID, plus
display metadata and the exact authoritative score.

Illustrative shape only; adapt to existing API conventions:

``` json
{
  "sources": [
    {
      "source_type": "AssessmentSession",
      "source_id": 123,
      "title": "November Assessment",
      "date": "2026-11-15",
      "score": 82.0
    },
    {
      "source_type": "RankingConsolidation",
      "source_id": 456,
      "title": "2026/27 Season Consolidation",
      "date": "2026-11-20",
      "score": 76.0
    }
  ]
}
```

The backend, not React, filters by eligibility, publication,
permissions, and score completeness. Keep the response compatible with
existing callers where practical.

## 6.3 Preview

Inspect whether the existing source response or calculation endpoint
already provides a non-persisting preview.

Preferred: - Reuse `SkillLevelFromScore`. - If needed, add a preview
operation that accepts source type and ID, resolves the score
server-side, and returns the resulting level without persisting. - Do
not implement the score-to-level mapping in TypeScript. - Do not accept
a client-supplied score as authoritative.

If the source listing response can safely include a preview result from
the same resolver, that may avoid an extra request.

## 6.4 Calculation service and endpoint

Reuse the existing player calculation endpoint and
`PlayerSkillLevelInference`.

Verify: - supported source types and parameters; - authorization; -
publication checks; - score lookup; - mapping; - calculated-level
persistence; - source metadata/history; - error response conventions.

Extend the existing service to support Ranking Consolidation if missing.

The service must: - accept exactly one source; - resolve source
server-side; - verify eligibility and published status; - verify player
membership and valid score; - calculate via `SkillLevelFromScore`; -
persist via the existing calculated-level mechanism; - record source
type, source ID, score, and timestamp using existing fields/history
where available; - return the saved result.

Do not weaken the published-source requirement. Eligibility is an
additional requirement.

## 6.5 Authorization and security

-   Reuse current policies/authorization mechanisms.
-   Enforce access in source listing and calculation actions.
-   Do not rely on hiding UI controls.
-   Reject arbitrary or inaccessible source IDs.
-   Reject ineligible, draft, or withdrawn sources even when submitted
    directly.
-   Reject another player's score/source association.
-   Validate source type against an allowlist; do not constantize
    arbitrary input.
-   Preserve account, organisation, and tenant boundaries.

## 6.6 Protect the defined level

Verify the calculation updates only the existing calculated-skill-level
attribute/association.

Add regression tests proving `PlayerProfile.level` is unchanged after
every calculation path.

# 7. Frontend implementation

## 7.1 Types and API client

-   Add the eligibility property to Assessment Session and Ranking
    Consolidation types.
-   Include it in create/update payloads.
-   Update API response types.
-   Represent both source types safely, preferably with a discriminated
    union.
-   Do not duplicate score-to-level mapping in TypeScript.

## 7.2 Source forms

-   Add checkbox/toggle and helper text to each create/edit form.
-   Initialise from persisted API values.
-   Include in create/update requests.
-   Ensure saving scores or publishing does not reset the setting.
-   Add tests for default, edit-state, checked/unchecked, and
    unrelated-save behaviour.

## 7.3 Calculation UI

Inspect and reuse `CalculateSkillLevelPage.tsx`.

If it is route-specific, extract reusable source
selection/preview/confirmation logic into a component or hook. Keep
route loading/navigation in the page. Do not embed a page component
directly if it depends on route params or page-level assumptions
unavailable in `PlayerDetail.tsx`.

Expected states: 1. Loading sources. 2. No eligible sources. 3. Sources
available, none selected. 4. Source selected and preview available. 5.
Confirmation in progress. 6. Saved successfully. 7. API or permission
error.

## 7.4 Ranking shortcut

If included: - Add per-player action. - Pass player and session IDs to
the shared flow. - Preselect the session. - Hide action for incomplete
scores, ineligible/unpublished session, or unauthorised user. - Preserve
keyboard accessibility and mobile layout.

# 8. Testing strategy

## 8.1 API model/request tests

For both source types: - eligibility defaults to false; - true and false
values persist; - API response returns the saved value; - unauthorised
users cannot change it.

## 8.2 Source listing tests

-   Includes eligible published Assessment Sessions with complete player
    scores.
-   Includes eligible published Ranking Consolidations with valid player
    average scores.
-   Excludes ineligible sources.
-   Excludes draft and withdrawn sources.
-   Excludes missing player assessment/row.
-   Excludes nil/incomplete scores.
-   Enforces account/organisation access.
-   Returns both source types.
-   Does not expose unauthorised source data.

## 8.3 Calculation service tests

Assessment Session: - uses canonical assessment score; - rejects
nil/incomplete score; - rejects ineligible source; - rejects unpublished
source.

Ranking Consolidation: - uses stored `average_score`; - does not
recalculate average; - rejects missing row or nil average; - rejects
ineligible or unpublished/withdrawn source.

Shared: - uses the same `SkillLevelFromScore` resolver; - persists
through existing mechanism; - records correct source and score
information; - preserves `PlayerProfile.level`.

## 8.4 Frontend tests

-   New source eligibility defaults unchecked.
-   Edit forms display saved setting.
-   Create/update payloads include the setting.
-   Saving scores/publishing preserves it.
-   Calculation UI displays both source types and correct scores.
-   Empty state appears when no eligible source exists.
-   Preview is consistent with API.
-   Confirmation calls calculation endpoint once.
-   Cancel does not persist.
-   Success refreshes calculated level/history.
-   Defined/reference level remains separate and unchanged.
-   Ranking shortcut preselects correct player and session.

## 8.5 Regression tests

Run existing relevant suites for: - assessment scoring and
publication; - session ranking; - ranking consolidation
build/publish/withdraw; - player skill-level inference; - player
profile; - permissions and account scoping.

Do not change fixtures or snapshots merely to silence failures. Explain
intentional behaviour changes.

# 9. Implementation phases and AI prompts

Each phase should be completed and tested before starting the next.
Commit phases independently where practical. The AI agent must report
blockers rather than guessing.

## Phase 0 --- Repository audit and implementation map

### Tasks

1.  Inspect both repositories, branches, and working-tree state.
2.  Read existing skill-level calculation page, API
    service/controller/routes.
3.  Read Assessment Session and Ranking Consolidation models, forms,
    serializers, policies, and lifecycle transitions.
4.  Trace score and `average_score` generation and API exposure.
5.  Identify calculated-level persistence and source-history mechanism.
6.  Confirm the coach-defined `PlayerProfile.level` and separate
    calculated value.
7.  Identify exact frontend entry points for source forms, Player
    Profile, and Ranking tab.
8.  Produce a file-by-file implementation map and note discrepancies.

### Deliverables

-   Audit summary.
-   Existing endpoint/service/data-flow diagram.
-   Exact files likely to change.
-   Risks and blockers.

### AI prompt

> You are working on BeachVolleyballHub, with a Rails API and React/Vite
> frontend.
>
> Perform a read-only audit for the Skill Level Calculation Sources
> feature. Do not modify files.
>
> Requirements: - Coaches can mark Assessment Sessions and Ranking
> Consolidations as eligible sources. - A source must be both eligible
> and published to be selectable. - The user explicitly selects one
> source, previews the level, and confirms calculation. - Assessment
> Session uses the player's canonical assessment score. - Ranking
> Consolidation uses the player's stored `average_score`. - The
> coach-defined `PlayerProfile.level` is a reference and must never be
> overwritten. A separate calculated value already exists. - No
> provisional state, automatic calculation, automatic source selection,
> or duplicate calculated-level field.
>
> Inspect current models, migrations, services, controllers, routes,
> policies, serializers, frontend forms, `CalculateSkillLevelPage.tsx`,
> `PlayerDetail.tsx`, and session ranking components.
>
> Trace the complete flow from source creation/editing through
> publication, source listing, preview, calculation, persistence, and
> profile display.
>
> Return exact paths, classes, methods, components, endpoints, payload
> shapes, reusable logic, missing behaviour, security risks, and a
> minimal file-change plan. Cite repository locations. Do not guess and
> do not modify files.

## Phase 1 --- API eligibility attributes and persistence

### Tasks

1.  Check for equivalent existing attributes.
2.  Add only missing boolean fields.
3.  Default to false, non-null, and safely backfill.
4.  Add permitted parameters, serializers, and API response fields.
5.  Ensure create/update APIs persist values.
6.  Preserve current permissions.
7.  Add and run focused tests.

### Acceptance criteria

-   Both source types persist eligibility.
-   New records default to ineligible.
-   Existing records are safely backfilled.
-   API responses expose the setting.
-   Only authorised users can change it.
-   No calculation is triggered.

### AI prompt

> Implement Phase 1 only: persist source eligibility for Assessment
> Sessions and Ranking Consolidations.
>
> Inspect the Phase 0 audit and current code. Reuse an equivalent
> existing attribute if present; do not create duplicates.
>
> Add `eligible_for_skill_level_calculation` only where missing. Use
> false as the default, non-null at database level, and backfill
> existing records to false. Follow project conventions for migrations,
> models, strong parameters, serializers, and API responses.
>
> Ensure create/update APIs accept and return the setting. Preserve
> existing authorisation; do not grant new roles permission to edit
> source settings.
>
> Do not change calculation behaviour, add provisional fields, or alter
> `PlayerProfile.level`.
>
> Add and run focused tests for defaults, persistence, API payloads, and
> permissions. Report changed files, migration details, commands, and
> results. Stop if the architecture conflicts with the plan.

## Phase 2 --- Backend source listing, preview, and calculation

### Tasks

1.  Extend existing source listing to support both source types.
2.  Filter by eligibility, publication, permissions, player membership,
    and valid score.
3.  Use canonical Assessment Session score and stored consolidation
    `average_score`.
4.  Extend `PlayerSkillLevelInference` for Ranking Consolidation if
    needed.
5.  Enforce eligibility again in the calculation service.
6.  Reuse the existing resolver for preview.
7.  Resolve scores server-side; do not accept browser-supplied scores.
8.  Preserve calculated-level persistence and history.
9.  Add service and request tests.

### Acceptance criteria

-   Only eligible, published, valid sources are listed.
-   Both source types work.
-   Direct API calls cannot bypass rules.
-   Authoritative score is resolved server-side.
-   Existing score-to-level mapping is reused.
-   Defined/reference level remains unchanged.

### AI prompt

> Implement Phase 2 only: backend source listing, preview, and
> calculation support.
>
> Reuse the existing player source-listing endpoint,
> `PlayerSkillLevelInference`, and `SkillLevelFromScore`. Do not create
> a parallel calculation system.
>
> Assessment Session eligibility rules: source is eligible, published,
> authorised, contains the target player's assessment, and has a
> complete non-null canonical score.
>
> Ranking Consolidation eligibility rules: source is eligible,
> published, authorised, contains the target player's row, and has a
> non-null stored `average_score`.
>
> Exclude ineligible, draft, withdrawn, inaccessible, missing-row, and
> incomplete-score sources. Enforce every rule both when listing sources
> and when calculating.
>
> Never trust a score supplied by the frontend. Resolve the score from
> the source on the server. Use the existing resolver for preview and
> persistence. If a preview endpoint is necessary, it must not persist
> anything.
>
> Extend `PlayerSkillLevelInference` to support Ranking Consolidation if
> required, using stored `average_score`. Preserve existing
> persistence/history and never update coach-defined
> `PlayerProfile.level`.
>
> Add service, request/controller, authorisation, and regression tests.
> Run relevant suites. Report changed files and exact results. Do not
> start frontend work.

## Phase 3 --- Source eligibility controls in frontend forms

### Tasks

1.  Add setting to Assessment Session create/edit.
2.  Add setting to Ranking Consolidation create/edit.
3.  Add helper text.
4.  Initialise from persisted API data.
5.  Include in create/update payloads.
6.  Ensure score saves and publication preserve it.
7.  Add frontend tests.

### Acceptance criteria

-   Coaches can configure eligibility for both source types.
-   New records default unchecked.
-   Existing setting renders correctly.
-   No calculation is triggered.
-   Unrelated saves do not reset the setting.

### AI prompt

> Implement Phase 3 only: add source eligibility controls to Assessment
> Session and Ranking Consolidation create/edit interfaces.
>
> Use the API field and response shape from Phase 1. Follow existing
> form and permission-aware UI patterns.
>
> Add a checkbox/toggle labelled:
> `Make this available as a skill-level calculation source`
>
> Add helper text explaining that the source must be published before it
> can be selected and that enabling this setting does not calculate or
> update any player's level.
>
> Default unchecked for new records; populate from saved data when
> editing; include the value in create/update payloads; preserve it when
> saving scores, editing unrelated fields, and publishing.
>
> Do not trigger calculations or alter the defined Player Profile level.
>
> Add tests for defaults, edit initialisation, checked/unchecked
> persistence, and preservation during unrelated saves. Run relevant
> frontend tests and report outcomes.

## Phase 4 --- Player Profile source selection and confirmation

### Tasks

1.  Inspect and reuse `CalculateSkillLevelPage.tsx`.
2.  Extract reusable selection/preview logic if the page is
    route-specific.
3.  Add/refine calculation action in `PlayerDetail.tsx`.
4.  Display both source types and relevant metadata/scores.
5.  Require one selected source.
6.  Show preview from the backend resolver.
7.  Require confirmation.
8.  Persist and refresh profile/history.
9.  Add loading, empty, error, and success states.

### Acceptance criteria

-   Player Profile is the primary calculation entry point.
-   Both source types appear when eligible and published.
-   Only sources valid for that player appear.
-   Preview and saved result use the same resolver.
-   No persistence occurs before confirmation.
-   Defined/reference level remains unchanged.
-   No provisional state is introduced.

### AI prompt

> Implement Phase 4 only: complete the Player Profile skill-level
> calculation workflow.
>
> Inspect and reuse `CalculateSkillLevelPage.tsx` and the current Player
> Profile implementation. If the page is route-specific, extract
> reusable source selection, preview, and confirmation logic into a
> component or hook. Do not duplicate calculation logic or embed a
> route-level page if it depends on unavailable route state.
>
> The Player Profile must load eligible published sources for the
> player, distinguish Assessment Sessions from Ranking Consolidations,
> and display source title, date/season, and authoritative score. Allow
> exactly one selection. Show a preview from the backend resolver and
> require explicit confirmation before calling the calculation endpoint.
>
> After success, refresh calculated level and source/history
> information. Include loading, no-source, selection, preview,
> submitting, success, and error states.
>
> Keep the coach-defined/reference `PlayerProfile.level` separate and
> unchanged. Do not add provisional state, automatic calculation,
> automatic source selection, or a new calculated-level field.
>
> Add tests for source display, selection, preview, confirmation,
> cancellation, errors, successful refresh, and defined-level
> preservation. Run relevant tests and report results.

## Phase 5 --- Assessment Session Ranking shortcut

### Tasks

1.  Add per-player calculation action to Ranking tab if practical.
2.  Show only for published, eligible session and valid player score.
3.  Preselect current session and player.
4.  Reuse shared calculation UI and API.
5.  Keep preview and confirmation.
6.  Add frontend tests.

### Acceptance criteria

-   Coach can start calculation from Ranking tab.
-   Current session/player are preselected.
-   Same API and calculation flow are used.
-   No duplicate logic or automatic calculation.

### AI prompt

> Implement Phase 5 only: add a shortcut from the Assessment Session
> Ranking tab to calculate a player's skill level using the current
> session.
>
> Reuse the shared calculation component/hook from Phase 4. Do not
> create a second implementation.
>
> Show the action only when the session is published and eligible, the
> player has a complete valid score, and the current user is authorised.
> Preselect the current session and player, but still show score and
> level preview and require confirmation.
>
> Use the same API endpoint and persistence path as the Player Profile.
> Ensure mobile layout and keyboard accessibility.
>
> Add tests for visibility rules, preselection, confirmation, and
> successful refresh/navigation. If this shortcut requires
> disproportionate refactoring, report that and defer it rather than
> duplicating logic.

## Phase 6 --- End-to-end verification, security review, and documentation

### Tasks

1.  Run relevant API and frontend tests.
2.  Run lint, type checks, and formatting checks.
3.  Verify migrations against the supported database.
4.  Test full workflow for both source types.
5.  Test disabling eligibility after a calculation.
6.  Test direct API bypass attempts and permissions.
7.  Update documentation.
8.  Summarise deployment and migration steps.

### Acceptance criteria

-   Relevant automated checks pass.
-   No eligibility/publication/permission bypass exists.
-   Both source types work end-to-end.
-   Defined level is preserved.
-   Existing calculated-level history remains auditable.
-   No automatic or provisional behaviour exists.

### AI prompt

> Perform Phase 6 only: end-to-end verification and final review.
>
> Review Phases 1--5 against the product decisions in this document. Run
> relevant Rails model, service, request/controller, and policy tests;
> frontend unit/component tests; lint; type checks; formatting; and
> migration/schema checks.
>
> Verify: 1. Eligible published Assessment Session is selectable for a
> player with a complete score. 2. Ineligible, draft, and withdrawn
> Assessment Sessions are not selectable. 3. Eligible published Ranking
> Consolidation is selectable for a player with a valid stored average.
> 4. Ineligible, draft, withdrawn, missing-row, and nil-average
> consolidations are not selectable. 5. Preview does not persist. 6.
> Confirmation persists the calculated value and correct source
> information. 7. Disabling eligibility prevents future use but does not
> silently erase an existing result. 8. `PlayerProfile.level` is never
> changed. 9. Direct API calls cannot bypass eligibility, publication,
> permissions, or player/source membership.
>
> Review for duplicated logic, N+1 queries, unsafe parameters, stale
> frontend state, accessibility, and inconsistent terminology. Update
> relevant documentation.
>
> Provide a final report with changed files, migrations, tests actually
> run and their outcomes, known limitations, and deployment steps. Never
> claim a test passed unless it was run.

# 10. Cross-phase engineering requirements

## 10.1 Keep implementation minimal

-   Reuse existing models, services, routes, and UI components.
-   Add only the two eligibility attributes if missing.
-   Do not add a new calculated-level field.
-   Do not add provisional calculation records.
-   Do not create a new history model if existing history is sufficient.
-   Avoid unrelated refactoring.

## 10.2 Data integrity

-   Backend resolves score at calculation time.
-   Browser cannot submit an authoritative score or resulting level.
-   Source must be in the player's authorised account/organisation
    context.
-   Incomplete scores must not be interpreted as zero.
-   Consolidation uses stored `average_score`.
-   Eligibility does not replace publication or permission checks.

## 10.3 Performance

-   Filter eligible/published sources in backend queries, not in React
    after loading all records.
-   Avoid N+1 queries in source listing.
-   Add indexes only when justified by query patterns and table sizes.
-   Follow existing pagination/source-limit conventions.

## 10.4 Compatibility

-   Preserve existing calculation endpoint behaviour for current
    callers.
-   Update all frontend callers if request/response shapes change.
-   Handle older records safely through migration defaults.
-   Do not change score-to-level thresholds.

# 11. Acceptance test matrix

  ------------------------------------------------------------------------------------
  Source type         Eligible Status          Player score      Listed?   Calculable?
  --------------- ------------ ----------- ---------------- ------------ -------------
  Assessment                No Published                 82           No            No
  Session                                                                

  Assessment               Yes Draft                     82           No            No
  Session                                                                

  Assessment               Yes Withdrawn                 82           No            No
  Session                                                                

  Assessment               Yes Published     Nil/incomplete           No            No
  Session                                                                

  Assessment               Yes Published                 82          Yes           Yes
  Session                                                                

  Ranking                   No Published         76 average           No            No
  Consolidation                                                          

  Ranking                  Yes Draft             76 average           No            No
  Consolidation                                                          

  Ranking                  Yes Withdrawn         76 average           No            No
  Consolidation                                                          

  Ranking                  Yes Published        Nil average           No            No
  Consolidation                                                          

  Ranking                  Yes Published         76 average          Yes           Yes
  Consolidation                                                          
  ------------------------------------------------------------------------------------

Additional checks: - User lacks permission: source is not listed and
calculation is rejected. - Source is outside authorised
account/organisation scope: source is not listed and calculation is
rejected. - Eligibility disabled after a previous calculation: existing
result remains, but source cannot be used for a new calculation. -
Recalculation using another source requires explicit confirmation and
records the new source. - `PlayerProfile.level` remains unchanged in
every scenario.

# 12. Final expected user experience

When creating an Assessment Session or Ranking Consolidation, the coach
can choose whether it should be available as a skill-level calculation
source.

Once published, an eligible source appears on a player's profile only if
that player has a valid score in it.

The coach opens the Player Profile, selects one eligible source, reviews
the score and calculated-level preview, and confirms. The application
saves the calculated skill level and source information.

If several sources are eligible, the coach chooses which one to use. The
system does not guess, combine sources, or automatically update the
player's calculated level.

The coach-defined `PlayerProfile.level` remains a separate reference
value throughout.
