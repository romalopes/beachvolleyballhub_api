# BeachVolleyballHub --- Curated Places to Play

## Implementation plan and AI coding prompts

**Date:** 15 December 2026\
**Repositories:**\
- `romalopes/beachvolleyballhub_api` -
`romalopes/beachvolleyballhub_frontend`

**Status:** Proposed plan. The coding assistant must re-audit the
current local checkouts before implementation.

------------------------------------------------------------------------

## 1. Objective

Add a curated discovery feature to the Home page that shows recognised
beach-volleyball playing locations near the user's effective map
coordinates.

Each Location card should show: - Location name and locality/address. -
Distance from the current Home/map location. - Number of active
Organisations associated with the Location. - Number of active
**independent Groups** associated with the Location (Groups not
belonging to an Organisation).

Only Locations explicitly marked as places to play should appear.

The Curator/Admin should make this classification when approving a
Location proposal. The flag must not be inferred from the fact that a
Location is used by a tournament, training session, event, or
organisation.

## 2. Important existing implementation findings

The API already has a canonical `Location` model and a moderation
workflow. Do not introduce a second location catalogue or a parallel
approval system.

Current API structure inspected: - `app/models/location.rb` - Has
`status` (`active`, `archived`, `merged`). - Has `verification_status`
(`proposed`, `verified`, `rejected`). - Has `verify!(account)`,
`reject!`, `archive!`, and `activate!`. - Has `selectable` and
`usable_by` scopes. - Has associations to Organisations, Groups (through
default-location references), Training Sessions, Tournaments, Courts,
and Account Locations. -
`app/controllers/api/v1/locations_controller.rb` - Has `verify`,
`reject`, `archive`, and `activate` actions. -
`require_location_oversight!` protects moderation actions for
Curator/Admin. - `location_params` currently does not permit a
place-to-play flag. - Normal user proposals start as `proposed`. -
Curator/Admin-created Locations are currently marked verified
immediately. - `config/routes.rb` - Existing
`POST /api/v1/locations/:id/verify` route should be extended, not
duplicated. - `test/controllers/api/v1/locations_controller_test.rb` -
Already tests Admin and Curator verification and rejection, and
ordinary-user restrictions. - The existing frontend Home has a
`PlacesToPlay` component for nearby Organisations. Keep that
responsibility separate from the new Location discovery component.

The repository also contains existing Location implementation plans and
work for Location curation, organisation associations, and event
references. Reconcile this feature with the implemented code and current
documentation rather than reimplementing those earlier phases.

**Repository audit caveat:** The API paths above were inspected on the
GitHub default branch. Before coding, verify the current local branch
and inspect the frontend's current Home and moderation components. Do
not assume file names or UI routes that have not been confirmed locally.

## 3. Product and data decisions

### 3.1 New Location attribute

Add:

``` ruby
is_place_to_play: boolean, null: false, default: false
```

Semantics:

> `is_place_to_play` means this Location has been explicitly recognised
> by a Curator or Admin as a place where people can play beach
> volleyball.

It does not mean: - The Location has an Organisation. - The Location has
a Group. - The Location has a tournament or training session. - The
Location is a beach or park based on `location_type`. - The Location is
verified in the general sense.

A verified Location can have `is_place_to_play = false`.

### 3.2 Who can change the flag?

  -------------------------------------------------------------------------
  Actor           Create a proposal   Approve Location           Set/change
                                                         `is_place_to_play`
  -------------- ------------------ ------------------ --------------------
  Visitor                        No                 No                   No

  Signed-in                     Yes                 No                   No
  ordinary user                                        

  Organisation      Yes, subject to                 No                   No
  officer            existing rules                    

  Curator                       Yes                Yes                  Yes

  Admin                         Yes                Yes                  Yes
  -------------------------------------------------------------------------

The backend must enforce this. Hiding the checkbox in the frontend is
not an authorisation control.

Only the existing Location oversight permission should permit changing
the flag. Do not give organisation managers or ordinary users permission
to set it through generic Location update parameters.

### 3.3 Approval must capture the decision

Extend the existing verification action to accept the flag, for example:

``` json
{
  "is_place_to_play": true
}
```

The actual response envelope and parameter naming must follow existing
API conventions.

The approval operation must: 1. Authenticate the user. 2. Verify that
the user is a Curator or Admin. 3. Validate the requested flag value as
a boolean. 4. Save the verification status, verifier, verification
timestamp, and flag together. 5. Return the updated Location.

Use a database transaction so the Location cannot become verified while
the flag update fails, or vice versa.

The approval UI should make the decision explicit. Recommended wording:

**Recognise as a place to play?**

-   Checkbox:
    `This Location is a recognised beach-volleyball playing location`
-   Default: unchecked.
-   Helper text:
    `Enable this only when the Location is suitable for people to play beach volleyball. Its use for an event or tournament alone does not qualify it.`

Do not pre-check the box based solely on `location_type`, Organisation
associations, or event usage.

### 3.4 Curator/Admin direct creation

The current API allows Curator/Admin-created Locations to become
verified immediately. Do not leave this route as a way to bypass the
classification decision.

For privileged direct creation: - Include the same classification
checkbox in the creation form. - Permit the flag only for
Curator/Admin. - Save the flag with the initial verified state in one
transaction. - Default to false. - Record verifier and verification
timestamp as the existing code already does.

If the frontend does not have a separate privileged creation form,
inspect the current workflow and add the control at the point where a
privileged user creates and verifies the Location.

### 3.5 Changing the flag later

A Curator/Admin may later correct the classification through the
existing Location management interface.

Recommended behaviour: - Keep the flag editable only by Curator/Admin. -
Make the change explicit and save it through a dedicated
oversight-protected action or a carefully scoped existing update
action. - Do not allow ordinary `PATCH /locations/:id` callers to submit
the flag. - Consider recording who changed the classification and when
if the application already has an audit mechanism. Do not create a large
audit subsystem just for this feature.

Changing `is_place_to_play` must not alter `verification_status`,
`status`, or any Location associations.

------------------------------------------------------------------------

## 4. Home discovery behaviour

### 4.1 Component responsibility

Keep the current `PlacesToPlay` component for nearby Organisations.

Add a separate component, preferably:

`src/components/home/NearbyLocations.tsx`

Its responsibility is to discover curated playing Locations, not
Organisations.

Place it near the existing `PlacesToPlay` component on Home. Use the
same effective coordinates as the Home map. Do not create a second
geolocation state or a separate location-resolution flow.

### 4.2 Filtering rules

The nearby Locations query must return only Locations satisfying all of
these conditions:

-   `status = active`
-   `verification_status = verified`
-   `is_place_to_play = true`
-   Latitude and longitude are present and valid.
-   The Location is within the requested radius.

Use a default radius of 25 km, consistent with the existing Home nearby
discovery convention, unless the current product implementation
establishes a different shared constant.

Return the closest six Locations initially, or follow the existing Home
component's established limit if it has since changed.

A recognised playing Location must remain discoverable even if it
currently has: - No associated Organisation. - No associated independent
Group.

Do not filter out a venue just because its community counts are zero.

### 4.3 Card counts

Each card should display:

-   **Organisations:** count of distinct active Organisations associated
    with the Location.
-   **Independent groups:** count of distinct active Groups whose
    location is this Location and which are not linked to an
    Organisation.

Important: - Do not count Organisation-owned Groups as independent
Groups. - Do not count inactive, archived, or otherwise ineligible
records. - Do not double-count an Organisation because of duplicate
joins or multiple associations. - Confirm the actual Group/Organisation
association and status rules in the current schema before implementing
the query. - Counts should reflect the same visibility rules used by the
relevant public discovery experience. Do not leak private Group or
Organisation information through the counts.

### 4.4 Card content and interaction

Recommended compact card: - Location name. - Locality and administrative
area. - Distance, formatted consistently with existing nearby cards. -
`Organisations: N` - `Independent groups: N` - Link to the public
Location details page, if that route is public and implemented.

Do not invent a public detail route if the current application does not
have one. In that case, make the card non-clickable or link only to an
existing safe route.

Include loading, empty, error, and retry states. Follow the current BVBH
visual system.

### 4.5 Request lifecycle

Use Home's single effective coordinate source: - Browser geolocation. -
Existing IP fallback. - Existing Coogee fallback. - Coordinates resolved
from the user's submitted map/weather search. - The existing Use My
Location action.

When coordinates change: - Fetch the new nearby Locations. - Abort the
previous request or ignore stale responses. - Do not briefly display
results from the previous coordinates as if they belonged to the new
position. - Clean up on component unmount.

------------------------------------------------------------------------

## 5. Backend API design

### 5.1 Endpoint

Inspect existing routes and nearby search conventions first. A suitable
endpoint would be:

`GET /api/v1/locations/nearby?latitude=...&longitude=...&radius_km=25&limit=6`

If the codebase already has an equivalent nearby Locations route, extend
it rather than creating a duplicate.

The endpoint should be publicly readable only if its response contains
safe public data and the product intends Home discovery to work for
signed-out visitors. The existing general Locations index currently
requires authentication, so do not accidentally make that management
endpoint public. Prefer a dedicated read-only public discovery
action/route.

### 5.2 Response shape

Follow the project's existing response envelope and serializer
conventions. An illustrative response:

``` json
{
  "locations": [
    {
      "id": 123,
      "name": "Example Beach",
      "slug": "example-beach",
      "locality": "Sydney",
      "administrative_area": "NSW",
      "latitude": -33.92,
      "longitude": 151.26,
      "distance_km": 2.4,
      "organisations_count": 2,
      "independent_groups_count": 3
    }
  ]
}
```

Do not expose: - Proposer account details. - Verifier account details. -
Internal moderation notes. - Private organisation or group names. -
Private membership information. - Personal Account Location data.

### 5.3 Query implementation

-   Reuse the existing `GeoRadius` service/query patterns and coordinate
    validation used by other nearby searches.
-   Use safe SQL parameter binding.
-   Enforce maximum radius and result limit.
-   Sort by distance ascending, then stable ID as a tie-breaker.
-   Avoid N+1 queries.
-   Use distinct counts or pre-aggregated subqueries to prevent join
    multiplication.
-   Inspect existing indexes and query plans before adding indexes.
-   Do not implement distance calculations separately in Ruby if the
    existing database query utility already handles them.

### 5.4 Do not confuse Location usage with venue classification

The following must never automatically set the flag: - Creating a
Tournament. - Creating a Training Session. - Creating an event. -
Attaching a Location to an Organisation. - Setting a Group's default
Location. - Creating a Court. - Geocoding a Location. - Changing
`location_type`.

Only an explicit Curator/Admin classification action can set it to true.

------------------------------------------------------------------------

## 6. Phased implementation and AI prompts

Run each phase separately. The AI coding assistant should inspect the
current code before editing, keep changes focused, write tests, run
checks, and report exact results. Do not ask it to implement all phases
in one large change.

### Phase 0 --- Audit current implementation and reconcile documentation

**Deliverables** - Current API and frontend file inventory. - Existing
moderation UI and approval flow identified. - Existing nearby query and
Home component identified. - Group/Organisation association rules
confirmed. - Minimal implementation design and any discrepancies with
this plan documented. - No application code changes.

**AI prompt**

``` text
Audit both BeachVolleyballHub repositories before making changes:

- romalopes/beachvolleyballhub_api
- romalopes/beachvolleyballhub_frontend

Feature: add an explicit Location.is_place_to_play boolean, set by a Curator/Admin when approving a Location, and show nearby curated Locations on Home.

Inspect the current local branches, not just old documentation. In the API inspect:
- Location model, schema, migrations, scopes and associations.
- LocationsController create/update/verify/reject actions.
- LocationPayloads and serializers.
- Routes and authentication/role checks.
- Existing GeoRadius implementation and nearby endpoints.
- Group, Organisation, OrganisationLocation and default-location associations.
- Existing tests and fixtures.

In the frontend inspect:
- Home.tsx and its effective map coordinates.
- Existing PlacesToPlay component and API method.
- Location moderation/review list and approval UI.
- Location create/edit forms and API types/methods.
- Existing public Location detail routes, if any.
- Component and request test conventions.

Confirm that normal proposals are pending and that Curator/Admin direct creation currently verifies immediately. Identify every approval path, including bulk or alternate moderation actions if present.

Produce a concise audit with exact file paths, current behaviour, risks, proposed endpoint and test inventory. Identify the correct place to put the approval checkbox. Confirm how an independent Group is distinguished from an Organisation-owned Group.

Do not modify code. Do not create a new Location model, duplicate approval workflow, duplicate nearby search service, or duplicate Home geolocation state.
```

**Gate:** Review the audit and confirm the exact approval UI and
independent Group definition before proceeding.

### Phase 1 --- Add the database attribute and model behaviour

**Deliverables** - Additive migration. - `Location#is_place_to_play`
boolean. - Default false and non-null database constraint. - Model
tests.

**AI prompt**

``` text
Implement the Location.is_place_to_play attribute in the Rails API using the Phase 0 audit.

Requirements:
- Add a boolean database column named is_place_to_play.
- Set null: false and default: false.
- Existing Locations must all receive false; do not infer true from location_type, Organisation/Group associations, Courts, Training Sessions, or Tournaments.
- Keep this attribute independent from status and verification_status.
- Do not add a new model or a second venue catalogue.
- Follow existing migration naming and database conventions.

Add model/schema tests proving the default is false and values are persisted correctly. Confirm existing Location creation, verification, rejection, archive and merge behaviour remains unchanged.

Run the focused tests and report the exact migration and test results. Do not deploy or run production migrations.
```

**Gate:** Migration is additive, existing records default to false,
rollback is documented.

### Phase 2 --- Make classification part of approval

**Deliverables** - Extend existing verification action. - Transactional
verification + flag update. - Strong parameter and role protection. -
Tests for Admin, Curator and ordinary users.

**AI prompt**

``` text
Extend the existing Location approval workflow to capture is_place_to_play.

Use the existing LocationsController#verify route/action and Location#verify! method where appropriate. Do not create a second approval endpoint.

Requirements:
1. The verification request accepts an explicit boolean is_place_to_play.
2. Only Admin and Curator can submit or change this value.
3. The verification status, verified_by_account, verified_at and is_place_to_play are saved atomically in one transaction.
4. If validation or persistence fails, neither the verification nor classification should be partially saved.
5. Ordinary users must not be able to set the flag through create, update, nested parameters, or crafted requests.
6. Preserve existing verification provenance requirements.
7. Do not infer the flag from Location type or associations.
8. Decide and test the behaviour when older clients call verify without the new parameter. Prefer a safe false default for an unclassified proposal, or explicitly document a compatibility rule that cannot silently classify a venue as playable.

Inspect all moderation/approval paths, including any alternate service or bulk action, and ensure they cannot bypass the classification decision.

Add request/controller/model tests for:
- Admin approves with true.
- Admin approves with false.
- Curator approves with true.
- Curator approves with false.
- Ordinary user cannot verify or set the flag.
- Ordinary user cannot set the flag through generic Location create/update.
- Invalid parameter is rejected safely.
- Failure does not leave a partially verified record.
- Existing verification provenance remains correct.

Do not modify the frontend in this phase.
```

**Gate:** Server-side tests prove the classification is restricted to
oversight roles and saved atomically with approval.

### Phase 3 --- Add the approval UI control

**Deliverables** - Checkbox in the existing moderation approval flow. -
Clear helper text and default unchecked. - API request includes the
decision. - Tests for approval interaction.

**AI prompt**

``` text
Add the is_place_to_play decision to the existing Location moderation/approval UI in the React frontend.

First inspect the actual review queue, Location details, approval dialog and API client. Reuse the existing moderation components and visual patterns. Do not build a separate moderation page.

When a Curator/Admin approves a proposed Location, show:

Label:
"Recognise as a place to play?"

Checkbox:
"This Location is a recognised beach-volleyball playing location"

Helper text:
"Enable this only when the Location is suitable for people to play beach volleyball. Its use for an event or tournament alone does not qualify it."

Requirements:
- Checkbox defaults to unchecked.
- Approval request sends the explicit is_place_to_play boolean.
- Show the control only to authorised Curator/Admin users.
- Do not infer or pre-check it from location_type, Organisation associations, Group associations, Courts, Training Sessions or Tournaments.
- Display a clear success/error state.
- Prevent duplicate submissions while approval is in progress.
- Keep rejection behaviour unchanged.
- Follow the existing design system and accessibility conventions.

Add tests for checked and unchecked approval, request payload, error handling, and role-based visibility. Do not change unrelated moderation UX.
```

**Gate:** A Curator/Admin can approve a proposal and explicitly choose
either value.

### Phase 4 --- Handle Curator/Admin direct Location creation

**Deliverables** - Classification checkbox on privileged creation
flow. - API accepts the flag only for Curator/Admin. - Direct creation
records verification and classification consistently.

**AI prompt**

``` text
Handle the existing API behaviour where Curator/Admin-created Locations are marked verified immediately.

Inspect the actual Location creation UI and controller flow. Ensure privileged direct creation cannot bypass the is_place_to_play decision.

Requirements:
- Add the same "Recognise as a place to play?" checkbox to the Curator/Admin creation form if such a form exists.
- Default it to false.
- Permit is_place_to_play on direct create only for Admin/Curator.
- Save the flag with the verified state, verified_by_account and verified_at atomically.
- Ordinary user proposals must always be created with is_place_to_play=false and verification_status=proposed.
- Ordinary users must not be able to submit the flag even if they craft the request.
- Do not change existing organisation-proposal attachment behaviour.
- Keep geocoding and verification provenance working.

Add tests for privileged create with true/false, ordinary proposal with a forged true value, and transaction failure. Add frontend tests for the privileged creation checkbox.

If there is no separate privileged creation UI, document the actual workflow and put the control at the existing point where the privileged user creates and verifies a Location. Do not add a redundant form.
```

**Gate:** No Curator/Admin creation path can accidentally mark a
Location as playable without an explicit decision.

### Phase 5 --- Support controlled reclassification

**Deliverables** - Curator/Admin-only edit control for existing verified
Locations. - Safe API mutation. - Tests that classification changes do
not change verification or lifecycle.

**AI prompt**

``` text
Add a controlled way for Admin/Curator to correct is_place_to_play on an existing Location.

Inspect the current Location detail/edit and oversight UI. Reuse it. Do not expose this field through ordinary user update parameters.

Requirements:
- Only Admin/Curator may change the flag.
- Use a dedicated oversight-protected action or a carefully scoped existing action.
- Do not change verification_status, status, verified_by_account or verified_at when only the classification changes.
- Do not alter Organisation, Group, Court, Training or Tournament associations.
- Display the current classification clearly.
- Confirm the change before saving if that matches existing moderation patterns.
- If the project has an audit mechanism, record who changed the flag and when. Do not build a new audit subsystem solely for this feature.

Add request and UI tests for authorised and unauthorised changes and for unchanged lifecycle/verification fields.
```

**Gate:** Classification can be corrected without re-verifying or
altering the Location's lifecycle.

### Phase 6 --- Implement nearby curated Locations API

**Deliverables** - Public read-only nearby discovery endpoint. - Safe
response serializer. - Correct active Organisation and independent Group
counts. - Request/query tests.

**AI prompt**

``` text
Implement nearby curated Location discovery in the Rails API.

First inspect existing GeoRadius, nearby organisation queries, serializers, Group/Organisation relationships and public visibility rules. Reuse existing geographic query utilities. If an equivalent endpoint already exists, extend it rather than duplicating it.

Proposed contract:
GET /api/v1/locations/nearby?latitude=...&longitude=...&radius_km=25&limit=6

The endpoint must:
- Be read-only and safe for anonymous Home discovery if that is consistent with the product's public Home experience.
- Not make the existing authenticated Location management index public.
- Return only Locations where status=active, verification_status=verified, is_place_to_play=true, and both coordinates exist.
- Filter to the requested radius.
- Default radius to 25 km and limit to 6, with strict upper bounds.
- Validate missing, partial, nonnumeric, non-finite and out-of-range coordinates using existing API error conventions.
- Sort by distance ascending and then stable ID.
- Include safe Location fields, distance_km, organisations_count and independent_groups_count.

Counts:
- Count distinct active Organisations associated with the Location.
- Count distinct active Groups whose Location is this Location and which are independent (not linked to an Organisation).
- Do not count Organisation-owned Groups as independent.
- Do not expose private names, membership data or private records.
- Do not exclude a curated Location merely because both counts are zero.

Avoid N+1 queries and join multiplication. Use safe SQL bindings and existing distance query patterns. Inspect query plans and existing indexes before adding any index.

Add request/query tests for:
- True and false flags.
- Proposed, rejected, archived and merged Locations.
- Missing coordinates.
- Radius boundaries and sorting.
- Default and capped limits.
- Invalid coordinates and radius.
- Duplicate Organisation associations.
- Independent versus Organisation-owned Groups.
- Inactive records.
- Zero-count Locations remain present.
- Anonymous access returns only safe public fields.
- Existing management index remains protected.

Do not modify the frontend in this phase.
```

**Gate:** API results are correctly filtered, sorted, counted, and safe
for public use.

### Phase 7 --- Add frontend API method and NearbyLocations component

**Deliverables** - Typed response and API method. - New
`NearbyLocations.tsx`. - Loading, empty, error and populated states. -
Component tests.

**AI prompt**

``` text
Implement the frontend client and Home component for nearby curated Locations.

Inspect the current API client, PlacesToPlay component, shared cards, styling and tests. Keep the existing PlacesToPlay component responsible for nearby Organisations. Add a separate component, preferably:

src/components/home/NearbyLocations.tsx

Add a typed API method for the nearby Locations endpoint. Follow existing API base URL, query parameter, error and AbortSignal conventions. Do not duplicate /api/v1 in the path.

Each Location card should show:
- Location name.
- Locality and administrative area/address.
- Distance.
- Number of active Organisations.
- Number of independent Groups.

Use existing links only. If there is no safe public Location detail route, do not invent one.

Requirements:
- Loading state.
- Empty state with helpful copy.
- Error state and retry.
- Responsive layout.
- Accessible labels and keyboard interaction.
- Consistent visual treatment with current Home cards.
- Do not display internal moderation data.
- Do not hide Locations whose community counts are zero.

Add API-client and component tests. Avoid new dependencies unless there is a demonstrated need.
```

**Gate:** The component works independently with mocked API responses
and all states are tested.

### Phase 8 --- Integrate into Home using the existing effective coordinates

**Deliverables** - NearbyLocations rendered on Home. - One authoritative
coordinate source. - Cancellation/stale-response tests.

**AI prompt**

``` text
Integrate NearbyLocations into Home.tsx.

Inspect the existing Home effective coordinate state and current PlacesToPlay integration. Use the exact same latitude/longitude values and coordinate lifecycle. Do not add another geolocation hook or coordinate fallback.

Requirements:
- Render NearbyLocations as a separate section from PlacesToPlay.
- Use the existing effective coordinates from the map.
- Refresh when browser geolocation, IP fallback, Coogee fallback, submitted search coordinates, or Use My Location changes the effective coordinates.
- Do not refresh from unsubmitted/unresolved search text.
- Abort previous requests or ignore stale responses.
- Do not show results for old coordinates as if they belonged to the new location.
- Clean up requests on unmount.
- Preserve existing Home weather, map, agenda and PlacesToPlay behaviour.

Add tests for initial coordinates, coordinate changes, search resolution, Use My Location, stale response handling, errors and unmount cleanup.
```

**Gate:** Both nearby sections always use the same current Home map
coordinates and do not interfere with each other.

### Phase 9 --- Full regression, security and performance review

**Deliverables** - Test report. - Security review. - Query performance
review. - Release and rollback notes.

**AI prompt**

``` text
Perform a focused end-to-end review of the curated Places to Play feature across both BeachVolleyballHub repositories.

Verify:
- Only Admin/Curator can set or change is_place_to_play.
- Ordinary users cannot forge the flag through create, update, nested parameters or alternate endpoints.
- Approval saves verification and classification atomically.
- Curator/Admin direct creation captures the same explicit decision.
- No event, tournament, training, organisation, group, court or geocoding flow sets the flag automatically.
- Nearby discovery returns only active, verified, explicitly curated, coordinate-bearing Locations.
- Counts distinguish independent Groups from Organisation-owned Groups and do not leak private information.
- Zero-count curated Locations remain discoverable.
- The existing PlacesToPlay Organisation component remains unchanged in responsibility.
- Home uses one effective coordinate source and handles stale requests.
- Public discovery does not expose the authenticated Location management API.

Run:
- Focused Rails model/request/query tests.
- Relevant full Rails test suite if practical.
- Frontend API/component/Home tests.
- Frontend lint and production build.
- git diff --check.

Review query plans, indexes, N+1 behaviour, response size and mobile layout. Report exact commands and results; distinguish existing failures from regressions. Provide migration/deployment order, smoke tests and rollback notes. Do not deploy or run production migrations without explicit approval.
```

**Gate:** Tests and security checks pass, and release steps are
documented.

------------------------------------------------------------------------

## 7. Acceptance criteria

1.  A new Location defaults to `is_place_to_play = false`.
2.  Existing Locations are migrated to false; no historical Location is
    automatically classified as playable.
3.  A Curator/Admin approving a proposal sees an unchecked
    classification checkbox.
4.  The Curator/Admin can approve with the flag true or false.
5.  Approval and classification are persisted atomically.
6.  A normal user cannot set the flag through any API path.
7.  Curator/Admin direct creation also captures the classification
    decision.
8.  A Curator/Admin can later correct the flag without changing
    verification or lifecycle status.
9.  Creating or linking a tournament, training session, event,
    organisation, group or court never changes the flag.
10. Home displays only active, verified Locations with
    `is_place_to_play = true` and valid coordinates.
11. Nearby results use the same effective coordinates as the Home map.
12. The default radius is 25 km and the initial result limit is six,
    subject to existing shared conventions.
13. Cards show distinct active Organisation counts and distinct active
    independent Group counts.
14. Organisation-owned Groups are not included in independent Group
    counts.
15. Curated Locations with zero Organisations and zero independent
    Groups still appear.
16. Private names, membership data and moderation information are not
    exposed by the public endpoint.
17. Existing nearby Organisation discovery continues to work
    independently.
18. Loading, empty, error, retry, coordinate-change and stale-request
    states are covered by tests.

## 8. Recommended implementation order

    Order Phase                                               Main repository
  ------- --------------------------------------------------- -----------------
        1 Audit and confirm actual UI/API paths               Both
        2 Add boolean migration and model tests               API
        3 Extend approval action transactionally              API
        4 Add approval checkbox                               Frontend
        5 Cover privileged direct creation                    Both
        6 Add controlled reclassification                     Both
        7 Implement nearby curated Locations API and counts   API
        8 Add API client and NearbyLocations component        Frontend
        9 Integrate into Home                                 Frontend
       10 Regression/security/performance review              Both

Keep the existing `PlacesToPlay` Organisation feature and the new
Location discovery feature separate. Avoid renaming the existing
component in this work unless the audit finds a compelling reason.

## 9. Final recommendation

Treat `is_place_to_play` as a **curation decision**, not a technical
property inferred from other records.

The approval action is the natural place for that decision. The same
explicit choice must be present when Curator/Admin creates a Location
that is verified immediately. Keep the flag false by default, enforce
permissions in Rails, and make the Home discovery endpoint depend on
both verification and the explicit classification.

This gives BVBH a clean distinction between: - a Location that exists in
the system; - a Location that has been verified as a canonical
Location; - a Location that has specifically been recognised as a place
to play beach volleyball.
