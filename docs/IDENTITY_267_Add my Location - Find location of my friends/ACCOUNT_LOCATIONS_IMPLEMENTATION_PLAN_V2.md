# BeachVolleyballHub – Account User Locations
## Suggested implementation plan, architecture and AI coding prompts

**Status:** Planning document  
**Feature:** Account-owned Origin, Base/Main Location and Current Location  
**Suggested documentation path:** `docs/IDENTITY_272_ACCOUNT_LOCATIONS/ACCOUNT_LOCATIONS_IMPLEMENTATION_PLAN.md`  
**Date:** 6 December 2026

---

## 1. Purpose and implementation philosophy

This document proposes an implementation approach for managing an Account's personal locations in BeachVolleyballHub.

It captures the product decisions made during planning and translates them into a suggested architecture, implementation phases, acceptance criteria and prompts for an AI coding agent.

> **Important – this is a suggested implementation, not an inflexible technical specification.**
>
> The AI coding agent must first inspect the current backend and frontend repositories, understand the actual architecture and conventions, and identify inconsistencies, duplication, obsolete assumptions, or better existing solutions.
>
> The agent is explicitly authorised to recommend and implement changes to this proposal when repository evidence supports doing so. It should prefer reusing existing models, services, policies, serializers, API patterns, components, map infrastructure and tests over introducing parallel implementations.
>
> The agent must explain material deviations and their reasons. It must not blindly follow this document when doing so would create duplicated functionality, conflict with current code, weaken security, or make the system harder to maintain.
>
> If a decision materially changes product behaviour, privacy, data ownership or scope, the agent should stop and ask for confirmation rather than silently changing it.

The goal is a coherent feature that fits BeachVolleyballHub's existing architecture—not simply to implement the file structure or class names proposed below.

## 2. Product goals

Allow an Account to configure up to three active personal location assignments:

1. **Origin** – where the user comes from, such as their hometown or place of origin.
2. **Base / Main Location** – where the user normally plays or trains.
3. **Current Location** – where the user is currently playing, staying or travelling.

All three are ordinary canonical `Location` records. Origin is **not** country-only and must not be represented by an artificial marker at a country's capital.

The feature should support:
- Manual location selection.
- Search of existing canonical locations.
- Proposing a location when an appropriate one does not exist, using the existing proposal workflow.
- Independent visibility for each assignment.
- Historical assignments when a location is changed.
- A map for the Account owner.
- Safe display of public locations on public profiles.
- A compact Dashboard summary linking to the Identity management page.

## 3. Confirmed product decisions

| Topic | Decision |
|---|---|
| Ownership | Account owns personal location assignments. |
| Roles | `origin`, `base`, `current`. |
| Origin | A normal canonical Location, like Base and Current. |
| Base | Normal playing/training location. |
| Current | Manually selected current/travel location. |
| Selection | Manual only in MVP. |
| GPS | Not part of MVP. |
| GPS privacy if introduced later | Coarse-only public visibility; no continuous tracking or raw GPS publication. |
| Visibility | `public`, `friends`, `private`, independently per assignment. |
| Default visibility | `private`. |
| Friends | Future functionality; disabled and denied by default in MVP. |
| History | Retain previous assignments when replaced. |
| Active assignment | At most one active assignment per Account and role. |
| Management UI | Identity → Locations. |
| Dashboard | Summary only; no duplicate management interface. |
| Public profiles | Only display locations authorised for public visibility. |
| Maps | Reuse existing Google Maps integration if suitable. |
| Location catalogue | Reuse existing canonical `Location` model and proposal workflow. |

### 3.1 Important interpretation of Current

Current is a manually selected place associated with the user's activities or travel. It is not a claim about the user's live physical position. It remains selected until the Account changes or removes it. Automatic expiry, scheduled future locations and GPS updates are outside MVP scope.

### 3.2 Visibility semantics

- `public`: visible to everyone through explicitly public surfaces.
- `friends`: reserved for a future Friends relationship feature. In MVP, no user should gain access through this setting; the UI should disable it and the backend must deny it.
- `private`: visible only to the owning Account.

Administrative privileges over the shared Location catalogue do not automatically grant access to private AccountLocation assignments.

## 4. Repository context and required discovery

Repositories:

- Backend: `https://github.com/romalopes/beachvolleyballhub_api`
- Frontend: `https://github.com/romalopes/beachvolleyballhub_frontend`

Known architecture context from earlier planning:
- Rails API backend and React/Vite frontend.
- Rails 8.1-era application.
- `Account` is the personal identity owner and may be linked to both `PlayerProfile` and `CoachProfile`.
- There is no `Person` model.
- Existing Location infrastructure includes physical venue records, location search, proposals, verification/moderation, geocoding, aliases, merging/archiving and Google Maps-related functionality.
- The Identity page is currently represented by `src/pages/Identity.tsx` (verify current path).
- Existing Location code previously inspected included `app/models/location.rb`, `app/controllers/api/v1/locations_controller.rb`, `app/models/account.rb` and `config/routes.rb` (verify current paths and state).

**These are discovery hints, not guarantees about the current repository.** The agent must inspect the actual checked-out branch and current files before making assumptions.

## 5. Suggested domain architecture

### 5.1 Reuse canonical Location

The existing `Location` model should remain the single catalogue of physical places.

Do not create:
- A second personal-location catalogue.
- A separate Origin location model.
- A duplicate location search endpoint.
- A second proposal or moderation workflow.
- A duplicate geocoding pipeline.

All three roles must reference a canonical `Location`.

The agent must inspect how the current Location model distinguishes verified, pending, rejected, archived or merged records, and reuse the existing rules for whether a Location is selectable by a given Account.

### 5.2 Suggested AccountLocation model

A new join/assignment model named `AccountLocation` is a reasonable starting proposal because it represents an Account's relationship to a Location with a role, visibility and history.

Suggested fields:

| Field | Suggested type | Notes |
|---|---|---|
| `account_id` | FK, not null | Owner Account |
| `location_id` | FK, not null | Canonical Location for every role |
| `role` | string/enum | `origin`, `base`, `current` |
| `visibility` | string/enum | `public`, `friends`, `private`; default `private` |
| `ended_at` | datetime, nullable | Null means active |
| timestamps | standard | Audit/history |

No `country_code` field is required to represent Origin. Country and locality information should come from the referenced canonical Location.

Suggested associations (adapt to actual conventions):

```ruby
# Account
has_many :account_locations
has_many :active_account_locations,
         -> { where(ended_at: nil) },
         class_name: "AccountLocation"

# AccountLocation
belongs_to :account
belongs_to :location

# Location
has_many :account_locations
```

Association dependency behaviour must be decided after inspecting existing deletion, archival and merge semantics. Avoid cascading deletion of shared canonical Locations merely because an Account is deleted. A restrictive association may be more appropriate, but follow established project conventions and explain the choice.

### 5.3 Validation and database integrity

Suggested invariants:
- `account_id` and `location_id` are required.
- Role is one of `origin`, `base`, `current`.
- Visibility is one of `public`, `friends`, `private`.
- Visibility defaults to `private`.
- Only one active assignment exists per Account and role.
- Historical rows remain after replacement.
- An assignment cannot reference an unusable Location under the existing domain rules.
- Account ownership is enforced by server-side scoping, not client-supplied IDs.

Suggested database protection:
- Foreign keys to accounts and locations.
- Unique partial index on `(account_id, role)` where `ended_at IS NULL`.
- Check constraints for allowed role and visibility, if compatible with the project's migration/database conventions.
- Indexes chosen from actual query patterns, not added indiscriminately.

The model should provide a clear, transaction-safe operation for replacing an active assignment. The old row is ended and a new row created in one transaction. If the new assignment fails, the old active assignment must remain intact.

Do not assume a PATCH should always create history. A visibility-only update should update the active assignment in place. A location change should end the previous assignment and create a new row. Confirm how role changes should be handled; the simplest safe approach may be to treat role changes as an end-and-create operation, or disallow role changes and require explicit replacement.

### 5.4 History and removal

Recommended semantics:
- Replacing a location: set the old assignment's `ended_at`, create a new active assignment.
- Removing a location: end the active assignment rather than physically deleting it, if history is retained consistently.
- Visibility-only change: update the active row.
- Never permit two active assignments for the same Account and role, including under concurrent requests.

The agent should examine whether the project has an established history/audit pattern and use it if it is better than this proposal.

## 6. Suggested backend architecture

### 6.1 Ownership and authentication

Resolve the owner from the authenticated request context, expected to be something like `Current.user.account` if that is the current application convention.

Never accept `account_id` from request parameters as the authority for ownership.

All owner endpoints must scope records through the authenticated Account. A user must not read, update, end or infer the existence of another Account's private assignments by guessing IDs.

### 6.2 Suggested API surface

Proposed owner endpoints (adapt route naming and nesting to existing API conventions):

| Method | Suggested route | Purpose |
|---|---|---|
| GET | `/api/v1/account/locations` | List the current Account's assignments |
| POST | `/api/v1/account/locations` | Create an assignment |
| GET | `/api/v1/account/locations/:id` | Read one owned assignment, if needed |
| PATCH | `/api/v1/account/locations/:id` | Change visibility or location |
| DELETE | `/api/v1/account/locations/:id` | End/remove an active assignment |

The agent may prefer a different route shape if the application already has a consistent Account-scoped resource pattern.

Existing canonical Location endpoints should be reused, subject to audit:
- `GET /api/v1/locations` for search.
- `POST /api/v1/locations` for proposing a new Location.

Do not duplicate them under AccountLocation.

### 6.3 Example payloads

Origin:

```json
{
  "account_location": {
    "role": "origin",
    "location_id": 123,
    "visibility": "public"
  }
}
```

Base:

```json
{
  "account_location": {
    "role": "base",
    "location_id": 456,
    "visibility": "private"
  }
}
```

Current:

```json
{
  "account_location": {
    "role": "current",
    "location_id": 789,
    "visibility": "private"
  }
}
```

These payloads are illustrative. Follow existing API naming, parameter wrapping, response and error conventions.

### 6.4 Authorization and public data

Use the existing authorization approach (for example Pundit policies) if present. A policy named `AccountLocationPolicy` is only a suggestion.

Expected rules:
- Owner can read all their own assignments and manage them.
- Unrelated users and anonymous visitors can see only public assignments through explicitly public surfaces.
- Friends visibility is denied in MVP.
- Admin/Curator roles do not automatically bypass private AccountLocation visibility.
- Public queries filter authorised rows in the database before serialization.
- Do not serialize private rows with a `private` flag to public clients; omit them entirely.
- Public profile endpoints must not reveal private location IDs, names, coordinates, counts or existence through side channels.
- Owner-specific responses should use suitable private/no-store cache headers where needed.
- Review caching, background jobs, search indexes, logs and analytics for accidental disclosure.

The exact public endpoint and serializer should follow the existing public profile architecture. Do not add a new public endpoint if an existing profile serializer can safely expose the authorised data.

### 6.5 Location usability and proposal workflow

The flow should be:
1. Search canonical Locations using the existing API.
2. Select an existing Location if appropriate.
3. If none is suitable, use the existing Location proposal endpoint.
4. Follow current proposal ownership and selection rules.
5. Admin/Curator reviews the proposal using the existing moderation workflow.
6. Once approved/usable, the Location is available according to existing rules.

Pending proposals must not become publicly discoverable merely because an Account references them. If the current system permits the proposing owner to select their own pending proposal, preserve that behaviour only through existing domain rules.

Do not trust browser-submitted coordinates as authoritative. Reuse existing geocoding and verification logic.

## 7. Suggested frontend architecture

### 7.1 Main management location

The primary interface should be **Identity → Locations**.

Do not duplicate the full management workflow on the Dashboard.

Suggested components (names and directories are illustrative; reuse existing components and patterns where possible):

```text
src/
  pages/
    Identity.tsx
  components/
    identity/
      LocationsSection.tsx
      AccountLocationCard.tsx
      AccountLocationForm.tsx
      AccountLocationPrivacy.tsx
      LocationSearchSelect.tsx
      AccountLocationsMap.tsx
```

The agent must inspect the existing Identity page structure, design system, form controls, API client, query/cache library, types and test setup before deciding whether new components are needed.

### 7.2 Identity interface

Display three clearly labelled sections/cards:
- Origin
- Base / Main Location
- Current Location

Each should support:
- Current selected Location.
- Relevant locality/region/country details.
- Edit/change.
- Remove.
- Independent visibility.
- Search and select existing Locations.
- Propose a new Location if no suitable result exists.
- Loading, empty, validation, save, cancel and error states.

Privacy selector:
- Public.
- Friends – disabled with a short “Coming later” explanation.
- Private.

Default new assignments to Private. Do not rely on the frontend default alone; the backend/database must also enforce it.

Use the same location presentation language for Origin, Base and Current. Origin may have contextual copy explaining “Where you come from”, but it should not use a separate country-only selector or special capital-city marker.

### 7.3 Dashboard

A compact summary may show configured locations and provide a link to Identity → Locations.

It should not:
- Provide a second full editor.
- Fetch private data through a public endpoint.
- duplicate location-selection logic.

### 7.4 Public profiles

Public PlayerProfile and CoachProfile surfaces may display public Account locations, because Account owns the assignments and can have both profile types.

The agent must check existing profile ownership and serializer boundaries to avoid duplicating the same data or exposing it in the wrong context.

## 8. Maps and location privacy

### 8.1 Identity owner map

The owner map may show all three of the owner's own assignments, including private assignments, because the owner is authorised to see them.

Use a legend or distinct marker treatment to identify:
- Origin
- Base
- Current

Origin is a normal canonical Location marker. Do not create a marker at a country's capital or infer a city from a country code.

### 8.2 Public maps

A public map must receive only locations that the viewer is authorised to see.

Do not send private coordinates to the browser and then hide the marker with CSS or JavaScript. Filtering must occur server-side before data reaches the public map.

Friends-only records remain unavailable to all non-owners in MVP.

### 8.3 Reuse map infrastructure

Before changing map code, inspect:
- Existing Google Maps loader/provider.
- API key and environment configuration.
- Existing map components and marker patterns.
- Existing styles and map utilities.
- Current organisation, training and tournament maps.

Reuse existing infrastructure if suitable. Avoid adding a second map provider or loading the Maps JavaScript API multiple times.

### 8.4 GPS exclusion

No GPS-based location detection or tracking is included in this feature.

If GPS is proposed later, it requires a separate product and privacy design:
- Explicit user initiation.
- Coarse-only public visibility.
- No continuous tracking.
- No raw personal GPS coordinate storage or publication.
- Clear separation between canonical venue coordinates and a person's live position.

## 9. Non-goals for MVP

Do not include these unless the user explicitly expands scope:
- GPS detection or continuous tracking.
- Automatic Current location expiry.
- Scheduled future travel locations.
- Multiple active Base locations.
- Friends-only visibility implementation.
- Nearby-player discovery map.
- Friends travel notifications.
- Location analytics.
- A second Location catalogue or proposal workflow.

Existing organisation, training and tournament locations must continue working as they do today.

---

# 10. Implementation phases

Phases are ordered by dependency. The AI agent should adjust the sequence if repository discovery identifies a better safe order, and explain why.

## Phase 0 – Repository audit and architecture decision

**Goal:** Establish the actual current architecture and produce an evidence-based implementation plan before changing code.

**Tasks:**
1. Inspect backend and frontend repository state, branch and working tree.
2. Inspect Account, User, PlayerProfile and CoachProfile relationships.
3. Inspect Location model, migrations, controllers, routes, serializers, policies, services, search, geocoding, proposals, moderation, merge and archive behaviour.
4. Find all existing location-related frontend components, API clients, types, hooks and tests.
5. Inspect Identity page and Dashboard.
6. Inspect public PlayerProfile and CoachProfile data paths and serializers.
7. Inspect Google Maps integration and every relevant map surface.
8. Inspect authentication, `Current` context and authorization conventions.
9. Inspect caching, background jobs and search indexing for location data.
10. Identify existing tests and test factories/fixtures.
11. Compare the proposed architecture with the actual implementation.
12. Identify duplication, conflicts, stale assumptions and opportunities to reuse existing code.

**Deliverables:**
- Current architecture summary with file paths.
- Proposed final architecture, including any deviations from this plan.
- Model/schema proposal.
- API and authorization proposal.
- Frontend component proposal.
- Map and privacy data-flow proposal.
- Test matrix.
- Risks and migration considerations.
- Explicit list of files likely to change.

**Exit criteria:** No code changes in this phase. The user/maintainer can review the audit and the agent's recommended changes before implementation.

### AI prompt – Phase 0

```text
You are working on the BeachVolleyballHub Account User Locations feature.

Read the complete ACCOUNT_LOCATIONS_IMPLEMENTATION_PLAN.md first.

CRITICAL INSTRUCTION:
This document is a suggested implementation, not an inflexible specification. Audit the actual repositories and current code. You are explicitly authorised to identify inconsistencies, duplication, obsolete assumptions, and better existing architecture. Recommend changes where they improve consistency, security, maintainability or reuse. Do not introduce a second implementation of functionality that already exists. Explain material deviations. Do not silently change product decisions about ownership, the three location roles, visibility or privacy; ask if a product-level decision must change.

Repositories:
- API: https://github.com/romalopes/beachvolleyballhub_api
- Frontend: https://github.com/romalopes/beachvolleyballhub_frontend

Perform a read-only audit. Do not edit files, generate migrations or change code.

Inspect at least:
- Account/User/PlayerProfile/CoachProfile ownership and associations.
- Location model, schema, controllers, routes, policies, serializers, services and tests.
- Existing location search, proposal, verification, geocoding, merging and archive flows.
- Identity page, Dashboard, public profile frontend/backend data flows.
- Google Maps integration and all existing map components.
- API client, types, caching, authentication and authorization conventions.
- Existing test patterns and factories.

Confirm whether AccountLocation is actually the best model and whether the proposed endpoints/components are appropriate. Identify all duplicated or reusable functionality.

Return:
1. Current architecture with exact paths.
2. Gaps between current code and this plan.
3. Recommended architecture, including justified deviations.
4. Proposed schema and database constraints.
5. API routes, payloads, response shapes and authorization.
6. Privacy threat model and data-flow analysis.
7. Frontend component and page plan.
8. Map integration plan.
9. Test matrix, including IDOR and private-data leakage.
10. Ordered implementation phases and exact likely files.
11. Risks, migration/rollback concerns and unresolved questions.

Do not assume paths or class names from the plan exist. Verify them.
```

## Phase 1 – Database and domain model

**Goal:** Implement the Account-to-Location assignment model and integrity rules.

**Tasks:**
1. Implement the model recommended by Phase 0 (provisionally `AccountLocation`).
2. Add migration and foreign keys.
3. Add role and visibility validations/enums following project conventions.
4. Ensure all roles require a canonical `location_id`.
5. Default visibility to Private at both model/database level where appropriate.
6. Enforce one active assignment per Account and role with a partial unique index or equivalent database-safe design.
7. Add history through `ended_at` or the existing project history convention.
8. Implement safe replacement/end behaviour.
9. Handle concurrent replacement attempts safely.
10. Add model and database constraint tests.
11. Add/update associations without changing ownership of PlayerProfile or CoachProfile.

**Important:** Do not add location fields to User, PlayerProfile or CoachProfile. Account owns the assignments.

**Exit criteria:**
- All three roles reference canonical Location.
- One active assignment per role is guaranteed.
- History is retained.
- Invalid role/visibility/ownership combinations are rejected.
- Existing Location lifecycle is unaffected.

### AI prompt – Phase 1

```text
Implement Phase 1 of the Account User Locations plan, using the Phase 0 audit as the source of truth.

Remember: the plan is a proposal. Follow the architecture approved after the audit. If implementation reveals a conflict or duplication, stop and explain the evidence before making a material architectural change.

Implement the Account-owned location assignment domain model:
- Roles: origin, base, current.
- Every role references the existing canonical Location.
- Visibility: public, friends, private.
- Default visibility: private.
- One active assignment per Account and role.
- Retain history when a location is replaced or removed.
- Visibility-only updates must not create unnecessary history.
- Use database constraints and indexes appropriate to the actual database.
- Make replacement transactional and safe against concurrent requests.
- Reuse existing Location usability/selectability rules.
- Do not create a second Location catalogue or proposal model.
- Do not add location ownership to User, PlayerProfile or CoachProfile.

Inspect existing association deletion behaviour before choosing dependent options. Deleting an Account must not accidentally delete shared canonical Locations.

Add comprehensive model, validation, constraint and history tests. Run the relevant backend test suite and report exact commands/results.

Do not implement controllers, routes or frontend in this phase unless the Phase 0 audit establishes that a small change is required for the model to be coherent. Report all changed files and migration/rollback considerations.
```

## Phase 2 – Owner API and Location integration

**Goal:** Let the authenticated Account manage its own location assignments.

**Tasks:**
1. Add owner-scoped API routes using existing route conventions.
2. Resolve Account from authenticated context.
3. Implement list/create/show/update/end operations as needed.
4. Scope every record to the current Account.
5. Reuse existing Location search and proposal endpoints.
6. Support visibility-only updates without replacing the assignment.
7. Support location replacement transactionally.
8. Validate selected Location through existing domain rules.
9. Return consistent response and error structures.
10. Add request/controller/service tests.

**Exit criteria:**
- Owner can manage all three roles.
- Cross-account access is prevented.
- Existing Location APIs remain the only catalogue/proposal APIs.
- Transactional replacement and error behaviour are tested.

### AI prompt – Phase 2

```text
Implement Phase 2 using the architecture confirmed in Phase 0 and the model from Phase 1.

Build the Account-owned API for managing Origin, Base and Current locations.

Requirements:
- Follow existing API route, controller, service, serializer and error conventions.
- Derive the owner from the authenticated request context (for example Current.user.account if confirmed by the audit).
- Never trust account_id from request parameters or request body.
- Scope reads and writes through the authenticated Account.
- Implement list/create/update/end operations required by the approved API design.
- Visibility-only updates update the current assignment.
- Changing a location ends the old assignment and creates the replacement transactionally.
- Reuse existing Location search and proposal endpoints. Do not duplicate the Location catalogue, search, proposal or moderation workflows.
- Reuse the current Location usability/selectability rules.
- Do not expose another Account's records through guessed IDs.
- Follow existing response, validation and error formats.

Add request/controller/service tests for:
- Owner CRUD.
- All three roles.
- Invalid roles and visibility.
- Missing or unusable Location.
- Pending proposal behaviour according to existing rules.
- Cross-account IDOR attempts.
- Transaction rollback when replacement fails.
- Concurrent or duplicate active assignments where testable.

Run relevant tests and report changed files, API examples and any deviations from the plan.
```

## Phase 3 – Privacy, authorization and security

**Goal:** Establish privacy-safe backend behaviour before public profiles or maps consume the data.

**Tasks:**
1. Implement authorization using the project's existing policy pattern.
2. Owner can read/manage own assignments regardless of visibility.
3. Public viewers can access only public assignments through approved public surfaces.
4. Friends visibility is denied in MVP.
5. Admin/Curator roles do not automatically access private assignments.
6. Filter records in database queries before serialization.
7. Omit private assignments entirely from public payloads.
8. Ensure private IDs, names, coordinates, counts and existence are not leaked.
9. Review cache headers and cache keys.
10. Review search indexes, logs, jobs and analytics for leakage.
11. Add security regression tests.

**Exit criteria:** Security tests prove that private data cannot be obtained through owner/public endpoints, direct IDs, profiles, map payloads or cache behaviour.

### AI prompt – Phase 3

```text
Implement Phase 3: privacy and authorization.

This phase is a release gate. Do not begin public profile or public map integration until its security tests pass.

Use the authorization architecture discovered in Phase 0. Do not assume a policy class name if the project uses another established pattern.

Rules:
- An Account owner can read and manage all their own assignments.
- Public viewers receive only public assignments.
- Friends visibility is denied to everyone except the owner in MVP; the Friends system is not yet available.
- Admin and Curator permissions over canonical Locations do not grant access to private AccountLocation records.
- Public database queries must filter visibility before serialization.
- Private records must be omitted entirely from public payloads.
- Do not expose private IDs, names, coordinates, counts, existence or other metadata indirectly.
- Never send private coordinates to an unauthorized browser/map and then hide them client-side.
- Apply appropriate private/no-store cache behaviour to owner-specific responses and audit shared caches.
- Inspect background jobs, logs, search indexes and analytics for accidental private data exposure.

Add tests for:
1. Owner can see own public/friends/private assignments.
2. Anonymous and unrelated accounts see only public assignments.
3. Friends assignments are denied in MVP.
4. Admin/Curator cannot bypass private visibility.
5. Guessed IDs and cross-account access do not disclose data.
6. Public serializers omit private records and fields.
7. No private coordinates reach public map/profile payloads.
8. Cache behaviour cannot serve one Account's private response to another.
9. Existing Location moderation permissions remain separate from personal-location privacy.

Perform a security review and report any remaining risk. Do not proceed to public UI integration if a critical privacy test fails.
```

## Phase 4 – Identity frontend management

**Goal:** Provide the Account owner with a clear interface for managing the three locations.

**Tasks:**
1. Inspect current Identity page and frontend conventions.
2. Add Origin, Base and Current sections/cards.
3. Reuse existing location search/select UI if available.
4. Reuse existing proposal flow.
5. Add independent privacy controls.
6. Disable Friends option with explanatory text.
7. Default new assignments to Private.
8. Add edit/change/remove interactions.
9. Add loading, empty, validation, success and error states.
10. Ensure responsive layout and accessibility.
11. Add frontend tests and API integration tests where appropriate.

**Exit criteria:** An Account can manage all three locations from Identity without duplicating location catalogue functionality.

### AI prompt – Phase 4

```text
Implement Phase 4: Identity → Locations frontend management.

Use the Phase 0 audit to follow the actual frontend architecture. The component names in the plan are suggestions only. Reuse existing design-system components, forms, location selectors, API hooks, query/cache patterns and types. Do not create duplicate components if suitable ones already exist.

The interface must manage:
- Origin: where the user comes from.
- Base / Main Location: where the user normally plays or trains.
- Current Location: where the user is currently playing, staying or travelling.

All three must use the same canonical Location search/selection behaviour. Origin is not country-only and must not use a country-only selector or artificial capital marker.

For each role:
- Display selected Location and useful locality/region/country information.
- Allow add, edit/change and remove.
- Allow independent visibility: Public, Friends (disabled, coming later), Private.
- Default to Private.
- Reuse the existing Location proposal workflow when no suitable result exists.
- Show loading, empty, validation, saving, success and error states.
- Make controls accessible and responsive.

Do not build a second full location editor on the Dashboard. Do not add GPS.

Add frontend tests for rendering, selection, role-specific updates, visibility, disabled Friends option, errors and removal. Verify API integration and run typecheck, lint, tests and production build using the repository's actual scripts.

Report changed files and any UI/architecture decisions that differ from the proposal.
```

## Phase 5 – Identity owner map

**Goal:** Show all three of the owner's configured locations on a map.

**Tasks:**
1. Audit and reuse existing Google Maps loader/provider and map components.
2. Add Origin, Base and Current markers.
3. Add a legend or clear marker distinction.
4. Owner map may display private assignments because the owner is authorised.
5. Ensure map data is obtained through an owner-authorised API response.
6. Add empty/loading/error states and mobile layout.
7. Avoid duplicate map script loading or new providers.
8. Test map data shaping and role markers.

**Exit criteria:** Owner can see their three locations, including private ones, without exposing them to other users.

### AI prompt – Phase 5

```text
Implement Phase 5: the Identity owner map.

First inspect the existing Google Maps integration and reuse its loader, provider, key configuration, styling, map utilities and marker components wherever possible. Do not add another map provider or duplicate script loading.

Display the Account owner's configured:
- Origin
- Base
- Current

Requirements:
- Use canonical Location coordinates.
- Distinguish the three roles with a clear legend or marker treatment.
- The authenticated owner may see their own private assignments.
- The map must use owner-authorised data, not a public endpoint.
- Do not treat Origin as a country-only value or place a marker at a country's capital.
- Do not add GPS or infer the user's physical position.
- Handle missing coordinates gracefully; do not invent coordinates.
- Add loading, empty and error states.
- Ensure responsive behaviour.

Do not weaken Phase 3 privacy rules. Verify that private owner data is not reused in shared/public caches or public map payloads.

Add tests for map data shaping and role markers where supported by the existing test setup. Report integration choices and changed files.
```

## Phase 6 – Public profiles and Dashboard summary

**Goal:** Display public Account locations in appropriate public profile surfaces and provide a compact Dashboard summary.

**Tasks:**
1. Inspect current public PlayerProfile and CoachProfile serializers/components.
2. Expose only public Account locations.
3. Avoid duplicating the same Account location data in inconsistent ways when an Account has both profiles.
4. Reuse privacy-aware serializers/scopes from Phase 3.
5. Add a compact Dashboard summary with a link to Identity → Locations.
6. Ensure public maps receive only authorised public records.
7. Add backend and frontend regression tests.

**Exit criteria:** Public surfaces expose public assignments only; private and friends assignments remain absent.

### AI prompt – Phase 6

```text
Implement Phase 6: public profile display and Dashboard summary.

Do not start unless Phase 3 privacy and authorization tests pass.

Inspect the current public PlayerProfile and CoachProfile architecture. Account owns the locations, and an Account may have both profile types. Reuse the existing profile serializers and frontend presentation patterns. Avoid duplicated or contradictory location data.

Public profile requirements:
- Display only assignments whose visibility is public.
- Do not expose private or friends assignments, IDs, coordinates, counts or existence.
- Use the privacy-safe backend scope/serializer established in Phase 3.
- If a public profile map is implemented, pass only authorised public locations to it.
- Do not allow admin/curator privileges to bypass personal-location privacy.

Dashboard requirements:
- Add only a compact location summary and a link to Identity → Locations.
- Do not duplicate the full location editor or proposal workflow.
- Use appropriately authorised data.

Add backend and frontend tests covering Accounts with PlayerProfile only, CoachProfile only, both profiles and no profiles, plus public/private/friends combinations.

Run regression tests for existing public profiles and Dashboard behaviour. Report all changed files and any data-flow concerns.
```

## Phase 7 – End-to-end QA, documentation and rollout

**Goal:** Verify the complete feature, protect existing location functionality and prepare a safe release.

**Tasks:**
1. Run backend model, request, policy and integration tests.
2. Run frontend unit/component tests.
3. Run lint, typecheck and production build.
4. Run migration up/down checks in a safe test environment.
5. Test all three roles and all visibility states.
6. Test replacement, removal and history.
7. Test proposal and moderation integration.
8. Test public profile privacy and map payloads.
9. Test owner map with private assignments.
10. Test Account with both PlayerProfile and CoachProfile.
11. Regression-test organisation, training and tournament location workflows.
12. Review query count/N+1 and indexes.
13. Review cache headers and privacy leakage.
14. Update feature documentation and implementation status.
15. Document deployment order, rollback and any data migration.
16. Confirm no GPS functionality was introduced.

**Exit criteria:** All relevant tests pass, privacy review is complete, migration/rollback is documented and existing location features remain functional.

### AI prompt – Phase 7

```text
Perform Phase 7: full QA, documentation and rollout preparation for Account User Locations.

Review the complete implementation against:
- The confirmed product decisions in this plan.
- The Phase 0 architecture audit and approved deviations.
- Backend and frontend conventions.
- Privacy and authorization requirements.

Run the appropriate commands discovered in each repository:
- Backend tests (models, requests, policies, services and integration).
- Frontend tests.
- Lint.
- Typecheck.
- Production build.
- Migration up/down or equivalent safe migration checks.

Manually or automatically verify:
1. Origin, Base and Current all use canonical Location records.
2. Each Account has at most one active assignment per role.
3. Previous assignments are retained when replaced/removed.
4. Visibility-only updates do not create unnecessary history.
5. New assignments default to Private.
6. Friends visibility is unavailable to non-owners in MVP.
7. Private data never reaches unauthorized API, profile, map, cache or search responses.
8. Owner map can show the owner's private locations.
9. Public profiles show only public locations.
10. Accounts with PlayerProfile and CoachProfile share Account-owned locations correctly.
11. Existing Location search/proposal/moderation workflows still work.
12. Organisation, training and tournament location functionality has no regression.
13. No GPS tracking or country-capital marker behaviour was introduced.

Inspect query efficiency, N+1 behaviour, database indexes and cache policy.

Update documentation with:
- Final architecture and any deviations.
- API contract.
- Privacy and authorization behaviour.
- Test commands/results.
- Migration and rollback instructions.
- Deployment sequence.
- Known limitations and deferred work.
- Implementation status.

Do not claim a test passed unless you actually ran it. Report failures and unresolved risks honestly. Do not deploy or perform destructive production actions without explicit approval.
```

---

# 11. Acceptance criteria

The feature is ready for release when all applicable criteria below are met.

## Product behaviour
- [ ] An Account can configure Origin, Base and Current.
- [ ] All three are normal canonical Location references.
- [ ] Origin is not country-only.
- [ ] Each role can be independently changed or removed.
- [ ] Current remains active until changed or removed.
- [ ] New assignments default to Private.
- [ ] Location changes retain previous assignments as history.
- [ ] Only one active assignment per role exists.

## Existing Location integration
- [ ] Existing search is reused.
- [ ] Existing proposal workflow is reused.
- [ ] Existing moderation and verification are reused.
- [ ] Existing Location usability rules are respected.
- [ ] No duplicate Location catalogue or proposal model is created.

## Privacy and security
- [ ] Ownership is Account-based.
- [ ] Owner is derived from authenticated context.
- [ ] Cross-account IDOR is prevented.
- [ ] Friends visibility is disabled and denied in MVP.
- [ ] Admin/Curator does not automatically access private personal locations.
- [ ] Private records are omitted from public responses.
- [ ] Private coordinates never reach unauthorized maps or clients.
- [ ] Cache and search behaviour do not leak private data.

## Frontend and maps
- [ ] Identity page manages all three roles.
- [ ] Location selection and proposal flows work.
- [ ] Visibility controls work.
- [ ] Owner map shows all configured locations the owner may access.
- [ ] Public profile displays public locations only.
- [ ] Dashboard contains a compact summary and link, not a second editor.
- [ ] Existing Google Maps integration is reused where appropriate.

## Quality
- [ ] Backend tests pass.
- [ ] Frontend tests pass.
- [ ] Lint, typecheck and production build pass.
- [ ] Migration and rollback are documented.
- [ ] Existing organisation, training and tournament location features pass regression tests.
- [ ] No GPS tracking has been introduced.

# 12. Deferred ideas

Keep these out of MVP unless separately approved:
- Friends-only visibility after Friends/Followers is implemented.
- GPS-assisted location selection with a dedicated privacy design.
- Automatic Current location expiry.
- Scheduled future locations.
- Multiple Base locations.
- Nearby-player / Explore map.
- Friends travel notifications.
- Location analytics.

# 13. Final instructions to the AI coding agent

1. Read this plan and the Phase 0 audit before coding.
2. Treat this plan as a product/architecture proposal, not an unquestionable blueprint.
3. Inspect actual repository code and current conventions.
4. Identify duplication and reuse existing functionality.
5. Recommend changes when the current architecture supports a better solution.
6. Explain material technical deviations and their trade-offs.
7. Preserve confirmed product decisions unless the user approves a change.
8. Treat privacy and authorization as release-critical.
9. Implement in small, reviewable phases.
10. Run tests and report actual results; never invent successful test outcomes.
11. Do not deploy, delete production data or perform destructive actions without explicit approval.
12. Keep documentation and implementation status current.

**Most important architectural principle:** Origin, Base and Current are three roles of the same canonical Location concept, owned by Account. Their differences are semantic and presentational—not separate location systems.
