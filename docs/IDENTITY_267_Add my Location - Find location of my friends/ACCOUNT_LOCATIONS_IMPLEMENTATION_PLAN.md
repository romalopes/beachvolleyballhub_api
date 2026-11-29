# Account Locations --- Detailed Implementation Plan

**Project:** BeachVolleyballHub\
**API:** https://github.com/romalopes/beachvolleyballhub_api\
**Frontend:** https://github.com/romalopes/beachvolleyballhub_frontend\
**Proposed docs directory:** `docs/IDENTITY_272_ACCOUNT_LOCATIONS/`\
**Status:** Planning specification

## 1. Objective

Allow each account to save three personal location assignments:

-   **Origin** --- the place the account considers its place of origin,
    normally a city or town.
-   **Base** --- the account's main or usual beach-volleyball location.
-   **Current** --- the place where the account currently plays, trains
    or is based.

Every assignment references an existing canonical `Location` record.
Reuse the existing Location catalogue, proposal, verification,
geocoding, moderation and map infrastructure. Do not introduce a
duplicate geographical model.

## 2. Confirmed decisions

  -----------------------------------------------------------------------
  Topic                               Decision
  ----------------------------------- -----------------------------------
  Ownership                           Account, not User, PlayerProfile or
                                      CoachProfile

  Roles                               `origin`, `base`, `current`

  Location reference                  Mandatory `location_id` for every
                                      role

  Origin                              Specific place, normally a
                                      city/town; not country-only

  Country                             Derived from the associated
                                      Location

  Current location                    Manually selected in MVP

  GPS                                 No GPS selection, tracking or raw
                                      GPS storage in MVP

  Future GPS privacy                  If GPS-assisted selection is added
                                      later, expose coarse location only

  Visibility                          `public`, `friends`, `private` per
                                      assignment

  Default visibility                  `private`

  Friends                             Reserved but disabled in MVP;
                                      always treated as non-public

  Location catalogue                  Reuse existing canonical Location
                                      domain

  Main UI                             Identity page, Locations section

  Map                                 Below the location cards

  Dashboard                           Compact summary may be added later

  Public profile                      Public assignments only

  Player discovery                    Future scope, excluded from this
                                      implementation
  -----------------------------------------------------------------------

## 3. Existing architecture to audit

Verify actual current implementation before coding. Expected relevant
API areas include:

-   `app/models/location.rb`
-   `app/controllers/api/v1/locations_controller.rb`
-   `app/models/account.rb`
-   `config/routes.rb`
-   `docs/IDENTITY_213_Location/IDENTITY_213_Location.md`
-   Authentication/current-account resolution, expected to use
    `Current.user.account`
-   Existing authorization policies, serializers, services, jobs and API
    tests

The existing Location domain is understood to support canonical places,
coordinates, country/locality and administrative-area data, location
types, aliases, pending/verified/rejected states, geocoding, moderation,
merging/archiving and directions URLs. Confirm these capabilities in
source.

Expected frontend areas include:

-   `src/pages/Identity.tsx`
-   `src/App.tsx`
-   Existing API client/hooks and account context
-   Location search/select and proposal workflow
-   Google Maps components and map configuration
-   Public profile and Dashboard components

Reuse existing components and conventions rather than creating parallel
systems.

## 4. Proposed data model

### 4.1 `AccountLocation`

Create an account-owned assignment model.

  ------------------------------------------------------------------------
  Attribute        Type                          Required Purpose
  ---------------- ---------------- --------------------- ----------------
  `id`             bigint                             Yes Primary key

  `account_id`     bigint                             Yes Owning account

  `location_id`    bigint                             Yes Canonical
                                                          Location

  `role`           string                             Yes `origin`, `base`
                                                          or `current`

  `visibility`     string                             Yes `public`,
                                                          `friends` or
                                                          `private`

  `ended_at`       datetime                            No Marks an ended
                                                          assignment if
                                                          history is
                                                          retained

  `created_at`     datetime                           Yes Timestamp

  `updated_at`     datetime                           Yes Timestamp
  ------------------------------------------------------------------------

Do not add `country_code`, latitude, longitude, address or duplicated
location name fields to `AccountLocation`. Those belong to `Location`.

Suggested associations:

``` ruby
class AccountLocation < ApplicationRecord
  belongs_to :account
  belongs_to :location
end
```

Add the corresponding association to `Account`, following repository
conventions.

### 4.2 Cardinality and history

At most one active assignment per account and role:

-   one active `origin`
-   one active `base`
-   one active `current`

If history is retained, old assignments remain with `ended_at` populated
and a new active record is created. Enforce active uniqueness at
database level, for example:

``` ruby
add_index :account_locations,
          [:account_id, :role],
          unique: true,
          where: "ended_at IS NULL",
          name: "index_account_locations_on_active_account_and_role"
```

Confirm database adapter support. If history is not consistent with
existing project conventions, decide in Phase 0 whether assignments
should instead be deleted. Do not mix behaviours.

### 4.3 Database constraints

Enforce:

-   non-null `account_id`, `location_id`, `role`, `visibility`;
-   foreign keys to accounts and locations;
-   role restricted to `origin`, `base`, `current`;
-   visibility restricted to `public`, `friends`, `private`;
-   no more than one active assignment per account and role.

Use existing migration and constraint conventions.

## 5. Location selection and lifecycle

All three roles use the same canonical Location selection pattern.

1.  Search the existing Location catalogue.
2.  Select a canonical record and store its `location_id`.
3.  If the place does not exist, reuse the existing Location proposal
    flow.
4.  Follow existing moderation and geocoding lifecycle.
5.  Respect existing `Location#usable_by?` or equivalent rules for
    pending Locations.
6.  Do not trust browser-supplied coordinates as authoritative.

Phase 0 must confirm whether Location supports selectable/searchable
city and town places. If not, extend the existing Location domain
compatibly. Do not create a separate `City`, `Country`, `AccountOrigin`
or geography model. Origin should not be artificially restricted to
volleyball venues.

## 6. API design

Final routes and response formats must follow conventions found in Phase
0. Proposed operations:

  ---------------------------------------------------------------------------------
  Method                  Endpoint                          Purpose
  ----------------------- --------------------------------- -----------------------
  `GET`                   `/api/v1/account/locations`       List signed-in
                                                            account's assignments

  `POST`                  `/api/v1/account/locations`       Create or replace an
                                                            assignment

  `GET`                   `/api/v1/account/locations/:id`   Show an authorized
                                                            assignment

  `PATCH`                 `/api/v1/account/locations/:id`   Update supported
                                                            fields, e.g. visibility

  `DELETE`                `/api/v1/account/locations/:id`   End/remove an
                                                            assignment
  ---------------------------------------------------------------------------------

Use the application's established account-scoped route pattern if
different.

### 6.1 Payload examples

Origin:

``` json
{
  "account_location": {
    "role": "origin",
    "location_id": 123,
    "visibility": "public"
  }
}
```

Base:

``` json
{
  "account_location": {
    "role": "base",
    "location_id": 456,
    "visibility": "private"
  }
}
```

Current:

``` json
{
  "account_location": {
    "role": "current",
    "location_id": 789,
    "visibility": "public"
  }
}
```

Every role requires `location_id`. There is no country-only Origin
payload and no `country_code` field on AccountLocation.

### 6.2 Ownership and parameters

-   Resolve the account from authenticated server-side context, expected
    to be `Current.user.account`.
-   Never accept `account_id` from request parameters.
-   Permit only supported role, location reference and visibility
    fields.
-   Validate that the Location is usable under existing rules.
-   Scope every owner operation to the authenticated account.

### 6.3 Response

Follow existing serializers. Example shape:

``` json
{
  "id": 42,
  "role": "origin",
  "visibility": "public",
  "location": {
    "id": 123,
    "name": "Coogee",
    "locality": "Coogee",
    "country_code": "AU",
    "latitude": -33.9205,
    "longitude": 151.255
  }
}
```

The exact Location fields must match existing serializers and
public-field rules.

## 7. Authorization and privacy

Privacy must be enforced on the server, not merely in React.

  Viewer                                                             Public   Friends   Private
  --------------------------------- --------------------------------------- --------- ---------
  Owning account                                                        Yes       Yes       Yes
  Anonymous visitor                                                     Yes        No        No
  Unrelated authenticated account                                       Yes        No        No
  Friend                                           No special access in MVP        No        No
  Admin/Curator                       No automatic personal-location access        No        No

Rules:

-   Owner can view/manage all their assignments.
-   Public viewers receive only `public` assignments.
-   `friends` is non-public until a real Friends relationship model and
    policy exist.
-   Admin/Curator moderation access to canonical Locations does not
    grant access to private personal assignments.
-   Filter in database queries before serialization.
-   Never send hidden records or private coordinates to public
    map/search responses.
-   Use private/no-store caching for owner-specific responses where
    appropriate.
-   Ensure shared caches cannot serve one account's private response to
    another.

Test anonymous, unrelated authenticated, owner and administrative
viewers, including direct-ID access attempts and alternate
serializer/map paths.

## 8. Identity frontend

Add a **Locations** section to `src/pages/Identity.tsx` using existing
layout/navigation conventions.

Three cards:

1.  **Origin** --- "Where are you from?" Select a city/town or other
    suitable canonical Location.
2.  **Base** --- "Your main volleyball location". Select the beach,
    club, venue or place where the user usually plays.
3.  **Current** --- "Where are you currently playing?" Select the
    current canonical Location.

Requirements:

-   Same Location search/select component and proposal workflow for all
    three roles.
-   Per-assignment visibility selector: Public, Friends, Private.
-   Friends disabled with a short explanation that it is not yet
    available.
-   Default new assignments to Private.
-   Loading, empty, no-results, proposal/pending, saving, validation and
    failure states.
-   Support replace and remove.
-   Prevent duplicate submissions.
-   Refresh map and query state after successful changes.
-   Preserve accessibility, responsive behaviour and existing Identity
    functionality.

## 9. Personal locations map

Place the map below the three cards.

-   Reuse existing Google Maps integration.
-   Show saved locations with clear Origin/Base/Current distinction.
-   Use coordinates from canonical Location records only.
-   If multiple roles point to the same Location, use a combined marker
    or clear list treatment; do not fabricate coordinate offsets.
-   Owner may see their own private markers on their Identity page.
-   Public maps receive only server-authorized public assignments.
-   Handle no assignments and Locations without coordinates.
-   Do not expose private marker data in URLs, logs, analytics, browser
    storage or shared caches.
-   Label it "Saved locations", never "Live location".
-   No GPS permission prompts, device location tracking or raw GPS
    storage.

## 10. Public profile and Dashboard

### Public profile

-   Display only `public` assignments.
-   Show role and canonical Location name.
-   Do not include Friends or Private assignments in API payloads.
-   If a public map is added, build it only from the server-filtered
    public collection.

### Dashboard

Optional later enhancement: compact Origin/Base/Current summary linking
to Identity → Locations. It must not create a second editing workflow or
bypass privacy.

### Player discovery

A map/search for players by location is explicitly out of scope. It
requires separate decisions about discoverability, privacy, filters,
pagination and location precision.

## 11. Non-goals

Do not implement:

-   continuous GPS tracking or background location collection;
-   automatic current-location updates;
-   raw device coordinate storage;
-   movement trails or analytics;
-   Friends relationship implementation;
-   player discovery/search map;
-   organization location changes;
-   a new City/Country/Geography model;
-   a second geocoding or map provider;
-   automatic public visibility;
-   default administrative access to private personal locations.

------------------------------------------------------------------------

# 12. Phased implementation plan and AI prompts

Complete phases in order. Each AI prompt must inspect current repository
code and docs before editing. Do not assume class names, routes,
components or policies without verification.

## Phase 0 --- Repository audit and implementation design

**Goal:** Establish a repository-specific design without changing
production code.

### Tasks

1.  Inspect API and frontend repositories, branch and working-tree
    status.
2.  Read Location model, controller, routes, serializers, policies,
    services, jobs, validations and tests.
3.  Read `docs/IDENTITY_213_Location/IDENTITY_213_Location.md` and
    related Location documentation.
4.  Confirm Location types and whether cities/towns can be represented
    and searched.
5.  Inspect Account and authentication/current-account resolution.
6.  Inspect public profile authorization and serialization.
7.  Inspect Identity page, API client, Location search/proposal UI and
    Google Maps integration.
8.  Identify test commands and project conventions.
9.  Decide history retention versus deletion based on existing
    conventions.
10. Record exact files, route pattern, response contract, risks and any
    unresolved decisions.

**Deliverables:** Audit document, confirmed file list, Location
city/town capability decision, history strategy. No production code
changes.

### AI prompt

> You are working on BeachVolleyballHub. Audit both repositories before
> implementing Account Locations:
>
> -   API: `romalopes/beachvolleyballhub_api`
> -   Frontend: `romalopes/beachvolleyballhub_frontend`
>
> The feature stores three account-owned assignments: `origin`, `base`,
> and `current`. Every assignment must reference an existing canonical
> `Location` through mandatory `location_id`. Origin is a specific
> place, normally a city or town, not a country-only field. Country and
> coordinates come from Location. Visibility values are `public`,
> `friends`, and `private`, defaulting to `private`. Friends is reserved
> and disabled in MVP. Current is manually selected; no GPS tracking or
> raw GPS storage.
>
> Inspect actual source and docs: Location model/API/lifecycle, Account,
> authentication/current-account resolution, authorization, serializers,
> routes, Identity frontend, Location search/proposal UI, maps, public
> profiles and tests. Read
> `docs/IDENTITY_213_Location/IDENTITY_213_Location.md` if present.
>
> Confirm whether Location can represent and search city/town places. If
> not, recommend the smallest compatible extension to the existing
> Location domain. Do not propose a separate City, Country or geography
> model.
>
> Identify project conventions for replacement/deletion and recommend
> whether old assignments should use `ended_at` or be deleted. Identify
> the safest account-scoped API pattern.
>
> Produce a detailed audit with exact paths, existing names and
> behaviours, test commands, proposed migration/API/UI changes, risks
> and unresolved decisions. Do not modify code. Do not invent details
> not found in the repositories.

## Phase 1 --- Database migration and AccountLocation model

**Goal:** Add persistence with database-enforced integrity.

### Tasks

1.  Create `account_locations` migration.
2.  Add mandatory `account_id` and `location_id` foreign keys.
3.  Add `role`, `visibility`, optional `ended_at`.
4.  Add role/visibility constraints and active uniqueness index.
5.  Add model and Account associations.
6.  Add validations and Location usability checks.
7.  Add model/association tests.
8.  If Phase 0 found city/town support missing, make only the approved
    compatible extension to Location.

**Acceptance criteria**

-   Every role requires canonical Location.
-   No `country_code` column on AccountLocation.
-   At most one active assignment per account and role, including
    concurrent writes.
-   Invalid roles/visibility rejected at model and database levels.
-   Foreign keys enforced and existing Location behaviour preserved.

### AI prompt

> Implement Phase 1 of Account Locations in the BeachVolleyballHub API
> repository, using the Phase 0 audit as source of truth.
>
> Create AccountLocation owned by Account, with mandatory `location_id`
> referencing canonical Location. Roles are exactly `origin`, `base`,
> `current`. Visibility is `public`, `friends`, `private`, default
> `private`.
>
> Every role, including Origin, uses a Location record. Do not add
> country_code, latitude, longitude, location name or address columns to
> AccountLocation. Do not create City, Country, UserLocation or another
> geography model.
>
> Add foreign keys, non-null constraints, role/visibility constraints
> and database-enforced uniqueness for one active assignment per account
> and role. If history is used, implement `ended_at` and an
> adapter-compatible partial unique index. Follow verified migration
> conventions.
>
> Add associations, validations and focused tests. Reuse existing
> Location usability rules. If city/town support requires extending
> Location, implement only the Phase 0-approved compatible change.
>
> Do not implement controllers, endpoints or frontend in this phase. Run
> migrations and relevant tests. Report changed files, schema, test
> commands/results and deviations.

## Phase 2 --- Account-scoped API and assignment lifecycle

**Goal:** Allow an authenticated account to manage its assignments.

### Tasks

1.  Add account-scoped routes following Phase 0 conventions.
2.  Implement list/create-or-replace/show/update/delete-or-end.
3.  Resolve owner exclusively from authenticated server-side context.
4.  Never accept client `account_id`.
5.  Validate role, visibility and Location usability.
6.  Replace assignments transactionally if retaining history.
7.  Handle uniqueness races and consistent error responses.
8.  Serialize Location using existing conventions.
9.  Add request/controller/service tests.
10. Confirm existing Location search/proposal endpoints remain reusable.

**Acceptance criteria**

-   Cannot read or modify another account's private assignments.
-   Client cannot assign records to another account using `account_id`.
-   Replacement leaves no duplicate active role.
-   API errors follow project conventions.
-   All roles use `location_id`.

### AI prompt

> Implement Phase 2: account-scoped Account Locations API in the
> BeachVolleyballHub API repository.
>
> Follow exact route/controller/service/serializer conventions found in
> Phase 0. Implement list, create/replace, show, visibility update and
> delete/end. Use the repository's established account-scoped route
> pattern.
>
> Resolve the signed-in account from server-side authentication context
> (expected `Current.user.account`). Never accept client `account_id` to
> determine ownership.
>
> Every role must reference canonical Location through `location_id`.
> Example:
>
> ``` json
> {
>   "account_location": {
>     "role": "origin",
>     "location_id": 123,
>     "visibility": "private"
>   }
> }
> ```
>
> Do not support country-only Origin. Do not duplicate Location fields.
> Reuse existing Location search/proposal endpoints and usability rules.
>
> If history is enabled, replacement must end the old active assignment
> and create the new one atomically. Handle uniqueness races. Deletion
> follows the Phase 0 decision.
>
> Add tests for authentication, ownership, invalid role/visibility,
> missing or invalid Location, unusable pending Location, replacement,
> uniqueness races and serialization. No frontend work in this phase.
> Run relevant API tests and report actual results.

## Phase 3 --- Authorization, privacy and public serialization

**Goal:** Enforce visibility server-side across all response paths.

### Tasks

1.  Implement reusable visibility query/policy logic.
2.  Owner endpoints return the owner's assignments.
3.  Public endpoints return only `public`.
4.  Treat `friends` as non-public in MVP.
5.  Do not grant Admin/Curator automatic private personal-location
    access.
6.  Filter before serialization and map generation.
7.  Review cache headers and shared caching.
8.  Test anonymous, unrelated authenticated, owner and admin/curator
    access.
9.  Test direct ID access to another account's record.
10. Test alternate serializers and nested resources for private data
    leakage.

**Acceptance criteria**

-   Public responses contain public assignments only.
-   Friends/private never visible to unrelated users.
-   Owner can access private assignments.
-   No hidden data is sent and merely hidden by frontend.
-   Shared cache cannot expose owner-specific responses.

### AI prompt

> Implement Phase 3: Account Locations authorization and privacy.
>
> The owner can view/manage all their assignments. Anonymous and
> unrelated authenticated viewers can see only `public`. `friends` is
> reserved and disabled, so treat it as non-public. Admin/Curator access
> to canonical Location moderation does not grant automatic access to
> private personal assignments.
>
> Filter in database queries before serialization. Never load private
> records into public responses and rely on React to hide them. Public
> profile and map endpoints receive only public assignments. Owner
> endpoints are scoped to the authenticated account.
>
> Review serializers, controllers, nested resources, map payloads,
> caches and query paths. Use private/no-store caching for
> owner-specific responses where appropriate; ensure shared caches
> cannot mix account responses.
>
> Add tests for anonymous, unrelated authenticated, owner, Admin and
> Curator viewers, direct-ID access attempts and private name/coordinate
> leakage. Run relevant tests. Report every endpoint/serializer where
> visibility is enforced.

## Phase 4 --- Identity page Locations UI

**Goal:** Let users manage Origin, Base and Current.

### Tasks

1.  Add Locations section to Identity page.
2.  Build Origin, Base and Current cards.
3.  Use the same Location selector for every role.
4.  Reuse Location proposal flow.
5.  Add per-assignment visibility selector.
6.  Default new assignments to Private.
7.  Disable Friends with explanation.
8.  Add loading, empty, no-results, pending proposal, saving, validation
    and error states.
9.  Support save, replace and remove.
10. Refresh map/query state after changes.
11. Preserve accessibility, responsive layout and existing Identity
    behaviour.

**Acceptance criteria**

-   Origin is a canonical Location, normally city/town.
-   Base and Current use same selector.
-   All assignments store `location_id`.
-   No country-only Origin control.
-   Friends cannot be selected.
-   New assignments default Private.

### AI prompt

> Implement Phase 4: Account Locations management UI in the
> BeachVolleyballHub frontend.
>
> Inspect current Identity page, API client/hooks, account state, form
> components, Location selector and proposal workflow. Reuse existing
> components; do not create parallel Location search/proposal systems.
>
> Add a Locations section with three cards: Origin, Base and Current.
> Every card selects a canonical Location and submits `location_id`.
> Origin is a specific place, normally city/town, not a country-only
> field. All three cards use the same selector and proposal workflow.
>
> Add visibility selector: Public, Friends, Private. Default new
> assignments to Private. Friends must be disabled with a short
> explanation that it will become available when Friends functionality
> exists.
>
> Implement loading, empty, no search results, proposal/pending, saving,
> validation and failure states. Prevent duplicate submissions. Support
> replacement and removal according to API contract. Refresh client
> state after changes.
>
> Follow responsive/accessibility conventions. No GPS, automatic
> location detection, player discovery or unrelated Identity changes.
> Add tests where supported. Run lint, typecheck, build and relevant
> tests. Report changed files and results.

## Phase 5 --- Personal locations map

**Goal:** Display saved locations without implying live tracking or
leaking private data.

### Tasks

1.  Reuse existing Google Maps integration.
2.  Place map below location cards.
3.  Render authorized assignments using canonical Location coordinates.
4.  Distinguish roles.
5.  Handle duplicate locations/coordinates truthfully.
6.  Handle missing coordinates and empty states.
7.  Owner sees own private markers.
8.  Public contexts receive only public assignments.
9.  Check URLs, logs, analytics and caches for private marker leakage.

**Acceptance criteria**

-   Map shows saved locations only.
-   Never presents a marker as live GPS position.
-   Owner sees all their own assignments.
-   Public map data contains public assignments only.
-   Cards work even if Location has no coordinates.

### AI prompt

> Implement Phase 5: Account Locations map in the BeachVolleyballHub
> frontend.
>
> Inspect existing Google Maps integration, map/marker components and
> configuration. Reuse them; do not add another provider or dependency
> without justification.
>
> Add a personal map below Origin/Base/Current cards on Identity. Build
> markers from Account Locations API response using latitude/longitude
> from canonical Location only. Distinguish roles. If roles share a
> Location, use a combined marker or truthful presentation; do not
> fabricate coordinate offsets.
>
> Label it as saved locations, never live location. No GPS prompts,
> tracking, background location or raw GPS storage.
>
> Owner may see private markers on their Identity page. Public maps must
> use only server-authorized public assignments. Check URLs, browser
> storage, analytics, logs and caches for private marker leakage.
>
> Handle no locations, missing coordinates, loading and map errors. Add
> tests and run lint/typecheck/build/test. Report privacy checks.

## Phase 6 --- Public profile and optional Dashboard summary

**Goal:** Show public assignments consistently; optionally add compact
owner summary.

### Tasks

1.  Inspect existing public profile API and frontend.
2.  Add AccountLocation data using Phase 3 filtering.
3.  Display role and canonical Location name.
4.  Ensure private/friends records are absent from payload.
5.  Add public map only if supported safely.
6.  Optionally add Dashboard summary linking to Identity.
7.  Add backend/frontend tests.

**Acceptance criteria**

-   Public profiles show public assignments only.
-   Hidden assignments are absent from serialized payloads.
-   Dashboard does not bypass privacy.
-   Existing profile/dashboard behaviour remains intact.

### AI prompt

> Implement Phase 6: public profile integration and, if straightforward,
> a compact Dashboard summary.
>
> Inspect existing profile API, serializers and frontend components. Add
> Account Locations only through Phase 3's privacy-filtered path.
>
> Public profiles show only assignments with `public` visibility. Do not
> expose Friends or Private assignments, coordinates or metadata
> revealing their existence. Do not rely on frontend filtering. Any
> public map must use only the filtered public response.
>
> Dashboard summary is optional: it may show Origin, Base and Current
> with a link to edit in Identity. Do not introduce a second editing
> workflow or weaken privacy.
>
> Test that private/friends records are absent from public API and
> frontend output. Run relevant backend/frontend tests. Do not implement
> player discovery or location-based player search.

## Phase 7 --- End-to-end QA, documentation and rollout

**Goal:** Validate feature and document operational details.

### Tasks

1.  Run migrations and backend tests.
2.  Run frontend lint, typecheck, build and tests.
3.  Test all roles and visibility values.
4.  Test Location search and proposal lifecycle.
5.  Test pending/verified/rejected Location behaviour.
6.  Test ownership and cross-account access.
7.  Test public profile and map privacy.
8.  Test responsive UI and map.
9.  Review logs, cache headers and error handling.
10. Update API and feature documentation.
11. Record deployment and rollback notes.
12. Confirm non-goals have not slipped into implementation.

### Manual QA matrix

  -----------------------------------------------------------------------
  Scenario                            Expected result
  ----------------------------------- -----------------------------------
  New account opens Identity          Three empty cards; no markers

  User sets Origin                    Canonical Location saved as
                                      `origin`

  User sets Base                      Canonical Location saved as `base`

  User sets Current                   Canonical Location saved as
                                      `current`

  Visibility omitted                  Defaults to `private`

  User tries Friends                  Disabled in UI; API never exposes
                                      it publicly

  Missing city/town                   Existing Location proposal flow
                                      used

  User replaces role                  At most one active assignment
                                      remains

  User removes role                   Ended/deleted per documented
                                      history decision

  Owner opens Identity                Sees all own assignments

  Anonymous opens profile             Sees public assignments only

  Another account requests private ID Denied/not found per API convention

  Admin/Curator views profile         No automatic private access

  Location lacks coordinates          Card works; no marker

  Two roles share Location            Map remains clear and truthful

  Public response cached              No private data in cached response

  Page refreshed                      Saved assignments and authorized
                                      markers return
  -----------------------------------------------------------------------

### AI prompt

> Complete Phase 7: end-to-end QA, documentation and rollout
> preparation.
>
> Review implementation against this specification and Phase 0 audit.
> Run migrations, relevant/full API tests, frontend tests, lint,
> typecheck and production build. Do not claim a command passed unless
> you ran it and checked its exit status.
>
> Test all roles, all visibility values, default Private, Location
> search/proposal, pending/verified Location rules, replacement/history,
> ownership, cross-account access, public profile serialization, map
> privacy, missing coordinates, duplicate Locations and responsive UI.
>
> Perform privacy review across controllers, serializers, public
> endpoints, maps, caches, logs, analytics and client storage. Confirm
> Friends is disabled and non-public. Confirm no GPS tracking or raw GPS
> storage was introduced.
>
> Update API docs and feature docs under
> `docs/IDENTITY_272_ACCOUNT_LOCATIONS/` (or directory agreed in Phase
> 0). Include architecture, schema, endpoints, payload examples,
> authorization matrix, UI behaviour, test results, migration/deployment
> notes and limitations.
>
> Report implemented scope, files changed, migration details, commands
> and actual results, manual QA outstanding, deployment/rollback notes,
> deviations and follow-up issues. Do not implement player discovery or
> other non-goals.

------------------------------------------------------------------------

## 13. Suggested documentation structure

``` text
docs/
└── IDENTITY_272_ACCOUNT_LOCATIONS/
    ├── README.md
    ├── PHASE_00_REPOSITORY_AUDIT.md
    ├── PHASE_01_DATABASE_AND_MODEL.md
    ├── PHASE_02_ACCOUNT_LOCATIONS_API.md
    ├── PHASE_03_PRIVACY_AND_AUTHORIZATION.md
    ├── PHASE_04_IDENTITY_FRONTEND.md
    ├── PHASE_05_PERSONAL_LOCATIONS_MAP.md
    ├── PHASE_06_PUBLIC_PROFILE_AND_DASHBOARD.md
    ├── PHASE_07_QA_AND_ROLLOUT.md
    └── IMPLEMENTATION_STATUS.md
```

Keep phase documents aligned with actual implementation. Do not mark a
phase complete until acceptance criteria and tests are verified.

## 14. Release checklist

-   [ ] Phase 0 audit completed and decisions recorded.
-   [ ] Location city/town capability confirmed or compatibly extended.
-   [ ] AccountLocation migration and constraints deployed safely.
-   [ ] API ownership derived server-side.
-   [ ] API tests cover roles and invalid inputs.
-   [ ] Privacy filtering enforced before serialization.
-   [ ] Friends disabled and treated as non-public.
-   [ ] Identity UI uses canonical Location selector/proposal workflow.
-   [ ] Default visibility is Private.
-   [ ] Map uses saved canonical Location coordinates only.
-   [ ] Public profiles show public assignments only.
-   [ ] No GPS tracking or raw GPS storage.
-   [ ] Backend and frontend CI checks pass.
-   [ ] Documentation and rollout/rollback notes updated.

## 15. Future enhancements --- separate issues

-   Friends relationship support and Friends visibility.
-   Optional GPS-assisted selection using coarse location only.
-   Player discovery by Origin, Base or Current.
-   Approximate-versus-exact public location controls.
-   Location-based tournament, training and organisation
    recommendations.
-   Dashboard map or richer location summary.
