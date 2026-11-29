# BeachVolleyballHub --- Slug-Based Resource URLs

## Detailed implementation plan for API issue #271

**Repository:** `romalopes/beachvolleyballhub_api`\
**Related frontend:** `romalopes/beachvolleyballhub_frontend`\
**Issue:** [#271 --- Use slugs instead of database IDs in
URLs](https://github.com/romalopes/beachvolleyballhub_api/issues/271)\
**Document status:** Proposed implementation specification\
**Prepared:** 28 November 2026

------------------------------------------------------------------------

## 1. Executive summary

The objective is to make public-facing BeachVolleyballHub URLs readable
and stable by identifying resources with slugs instead of exposing
numeric database IDs in URL paths.

Examples:

  ------------------------------------------------------------------------------------------
  Current-style URL                   Proposed URL
  ----------------------------------- ------------------------------------------------------
  `/api/v1/organisations/123`         `/api/v1/organisations/cbva-coogee`

  `/api/v1/accounts/45`               `/api/v1/accounts/romalopes`

  `/api/v1/tournaments/78`            `/api/v1/tournaments/nbva-summer-classic-2026`

  `/api/v1/training_sessions/91`      `/api/v1/training_sessions/monday-aa-women-training`
  ------------------------------------------------------------------------------------------

The examples are illustrative. Phase 0 must confirm the actual route
names, model names, controller structure and frontend URL conventions
before implementation.

This is not a replacement of database primary keys. Database IDs remain
the internal relational identifiers and should continue to be used for
foreign keys, joins and internal operations. Slugs become stable public
resource identifiers used in URLs.

The API already contains slug-related implementation. The work should
standardise and extend that implementation rather than introduce a
competing mechanism.

### Recommended architectural principles

1.  A slug is a public identifier; a database ID remains the internal
    identifier.
2.  Slugs are generated automatically when a record is created.
3.  A slug does not change merely because the record's name or title
    changes.
4.  Explicit slug changes are controlled, authorised operations.
5.  Old slugs remain resolvable through aliases or redirects.
6.  Slug uniqueness is enforced by the database, not only by
    application-level checks.
7.  Account slugs must not be generated from email addresses.
8.  Player and Coach profiles must have slugs independently of whether
    they are claimed or linked to an Account.
9.  Merging profiles must preserve old URLs and resolve them to the
    canonical record.
10. Legacy numeric URLs should continue to work during migration and,
    preferably, indefinitely.
11. API responses should return both `id` and `slug` during the
    transition and likely as the long-term contract.
12. Authorisation must be based on the resolved database record and its
    ownership/permissions, never on the slug itself.

------------------------------------------------------------------------

## 2. Current-state findings and audit requirements

The initial repository inspection identified an existing concern at:

-   `app/models/concerns/sluggable.rb`

Existing slug-related implementations were found or indicated for:

-   `Skill`
-   `Drill`
-   `Organisation`
-   `Location`
-   `Discipline`
-   `VideoCategory`

`Location` has an existing slug migration. `AssessmentSession` has a
separate `public_slug` used for sharing. That field has a different
purpose and should not automatically be replaced by the general resource
slug.

The existing `Sluggable` implementation was observed to regenerate slugs
when the source attribute changes. This is unsuitable as the default for
public URLs because a normal name edit could break bookmarks and
external links.

The initial inspection was not a complete audit of every model,
controller, route and frontend reference. The first implementation phase
must therefore verify all of the following rather than assuming that the
examples in this document correspond exactly to current source code.

### 2.1 API audit

Inspect:

-   All ActiveRecord models and concerns.
-   Existing `slug`, `public_slug`, `to_param`, and slug-generation
    callbacks.
-   Existing migrations, indexes, validations and database constraints.
-   Controllers that load resources using `find(params[:id])`.
-   Nested routes and nested resource lookups.
-   Serializers, presenters, Jbuilder views and API response contracts.
-   Search endpoints and filters.
-   Background jobs, mailers, notifications and generated links.
-   Importers, seed data, factories and fixtures.
-   Profile merge, claim and unclaim workflows.
-   Soft deletion, archival and canonical/merged-record behaviour.
-   Admin and moderation endpoints.
-   Any endpoints where a numeric ID is intentionally part of a
    non-public integration contract.

### 2.2 Frontend audit

Inspect the frontend repository for:

-   React Router route definitions.
-   Links constructed from `id`.
-   API service methods that accept IDs.
-   API request paths and query keys.
-   Detail pages, edit pages and nested resource pages.
-   Organisation, account, player, coach, training and tournament links.
-   Search result navigation.
-   Admin screens and moderation tools.
-   Email links and notification links consumed by the frontend.
-   Deep links, PWA shortcuts and saved/bookmarked routes.
-   Any code that assumes a route parameter is numeric.

### 2.3 Required audit deliverables

Phase 0 must produce:

1.  A model inventory with current slug status.
2.  A route/controller inventory showing how each resource is resolved.
3.  A list of frontend paths and ID-based link construction.
4.  A list of public links generated outside the frontend.
5.  A list of resources that can exist before an Account claims them.
6.  A list of resources with merge/canonical-record behaviour.
7.  A migration and rollout dependency map.
8.  A confirmed scope for issue #271, separating ordinary resources from
    share tokens and internal join records.

No schema or application changes should be made during this phase.

------------------------------------------------------------------------

## 3. Scope

### 3.1 Priority resources

The proposed first-class resource scope is:

  ------------------------------------------------------------------------
  Priority          Resource           Proposed slug     Notes
                                       source            
  ----------------- ------------------ ----------------- -----------------
  P0                Account            Public username;  Never email
                                       otherwise an      
                                       approved public   
                                       display-name      
                                       policy            

  P0                Organisation       Name              Existing
                                                         implementation to
                                                         standardise

  P0                PlayerProfile      Public display    Must work for
                                       name or           unclaimed
                                       configured        profiles
                                       profile name      

  P0                CoachProfile       Public display    Must work for
                                       name or           unclaimed
                                       configured        profiles
                                       profile name      

  P1                TrainingSession    Title             Check actual
                                                         model/route name

  P1                Tournament         Name/title        Check actual
                                                         model/route name

  P1                Location           Name              Existing slug
                                                         implementation

  P2                Group              Name              Confirm whether
                                                         it is a public
                                                         resource

  P2                TrainingTemplate   Name/title        Confirm model and
                                                         public route

  P2                TrainingSeries     Name/title        Confirm model and
                                                         public route

  P2                Court              Name              Confirm model and
                                                         public route

  P2                Analysis           Title or approved Respect privacy
                                       public label      and visibility

  Existing          Skill              Existing source   Standardise

  Existing          Drill              Existing source   Standardise

  Existing          Discipline         Existing source   Standardise

  Existing          VideoCategory      Existing source   Standardise
  ------------------------------------------------------------------------

This list is a candidate inventory, not a declaration that every named
model or endpoint currently exists. Phase 0 must confirm actual names
and scope.

### 3.2 Explicitly out of scope unless the audit demonstrates a need

Do not automatically add slugs to:

-   Join tables and pure many-to-many relationship records.
-   Internal audit records.
-   Password-reset tokens, invitation tokens or authentication
    credentials.
-   Payment, billing or subscription transaction records.
-   Private messages and private comments.
-   Short-lived workflow records.
-   Records that are only ever addressed through a parent resource and
    have no independent public URL.

### 3.3 AssessmentSession public sharing

`AssessmentSession.public_slug` appears to represent a shareable access
token or public-sharing identifier. Keep it conceptually separate from
the general resource slug.

The implementation must preserve the current visibility and
access-control rules. Do not expose an internal AssessmentSession merely
because it has a general slug. If a separate general slug is needed for
authenticated routes, document the distinction and test both access
paths.

------------------------------------------------------------------------

## 4. Recommended decisions

The following defaults should be adopted unless the product owner
explicitly chooses otherwise.

  -----------------------------------------------------------------------
  Decision                Recommended default     Reason
  ----------------------- ----------------------- -----------------------
  Account slug source     Explicit public         Avoid exposing
                          username; fallback to a email-derived
                          deliberate public       information
                          display-name policy     

  Slug stability          Immutable on ordinary   Preserve links
                          name/title changes      

  Explicit slug change    Authorised operation,   Safe corrections and
                          with old slug retained  rebranding
                          as alias                

  Legacy numeric URLs     Continue to support     Avoid breaking existing
                                                  clients and bookmarks

  Slug history            Dedicated alias/history Supports multiple
                          table                   historical slugs and
                                                  profile merges

  API response            Return both `id` and    Smooth migration; IDs
                          `slug`                  remain useful
                                                  internally

  Uniqueness              Unique per resource     Same slug can exist in
                          table/model             different resource
                                                  types

  Collision handling      Deterministic numeric   Predictable and easy to
                          suffix                  explain

  Case handling           Lowercase canonical     Consistent URLs
                          slugs                   

  Trailing slash          Follow existing API     Avoid inconsistent
                          conventions             routing

  Slug source edits       Do not regenerate slug  Decouple display name
                          automatically           from URL

  Merged records          Old slug resolves to    Preserve external links
                          canonical record        

  Deleted records         Follow existing         Avoid stale links
                          deletion policy; do not resolving to unrelated
                          silently reassign old   records
                          slug                    
  -----------------------------------------------------------------------

### 4.1 Account slug policy

Do not use the email address or email local-part as a slug source.

Preferred order:

1.  A public username explicitly selected or confirmed by the Account
    owner.
2.  If the product does not yet support usernames, a
    display-name-derived slug under a documented policy.
3.  If the generated value is not unique, append a deterministic suffix.

The Account public slug must not expose private contact details. The
implementation must not use a hidden email value as a fallback.

### 4.2 Profile slug policy

PlayerProfile and CoachProfile may be created before a person registers
or claims the profile. Their slug lifecycle must therefore not depend on
an Account existing.

If two profiles have the same display name, use deterministic suffixes.
Do not append sensitive details such as email addresses, phone numbers
or dates of birth to resolve collisions.

If a profile is merged into another profile, preserve the old slug as an
alias to the canonical profile.

### 4.3 Slug aliases

Recommended conceptual table:

`slug_aliases`

  -----------------------------------------------------------------------
  Column                              Purpose
  ----------------------------------- -----------------------------------
  `id`                                Internal primary key

  `sluggable_type`                    Polymorphic resource type, if the
                                      project uses a polymorphic design

  `sluggable_id`                      Canonical resource database ID

  `slug`                              Historical slug

  `created_at`                        Alias creation time

  `updated_at`                        Alias update time, if standard
                                      timestamps are used
  -----------------------------------------------------------------------

Required constraints and indexes:

-   Unique index on the canonical resource type plus slug, if using
    polymorphic aliases.
-   Index on `sluggable_type, sluggable_id`.
-   Non-null resource reference and slug.
-   Foreign-key strategy appropriate to the chosen association design.
-   Do not permit an alias to conflict with a current slug belonging to
    another record of the same resource type.

A polymorphic table does not receive a conventional foreign key to
multiple target tables. The implementation must explicitly document how
referential integrity is maintained. An alternative is one alias table
per resource type. Choose the simplest approach consistent with the
existing application architecture and database constraints.

The resolver must check current slugs and aliases without accidentally
resolving an alias to an unrelated resource.

------------------------------------------------------------------------

## 5. Slug format and generation rules

### 5.1 Canonical format

A canonical slug should:

-   Be lowercase.
-   Use hyphens between words.
-   Transliterate common accented characters where practical.
-   Remove or normalise punctuation.
-   Avoid leading or trailing hyphens.
-   Collapse repeated hyphens.
-   Have a documented maximum length.
-   Avoid reserved route words where they would conflict with static
    routes.
-   Be stable after creation.

Examples:

  Display value                   Example slug
  ------------------------------- -----------------------------
  `CBVA Coogee`                   `cbva-coogee`
  `Volleyball NSW`                `volleyball-nsw`
  `João Silva`                    `joao-silva`
  `Beach Volleyball – AA Women`   `beach-volleyball-aa-women`
  `NBVA 2026/27`                  `nbva-2026-27`

### 5.2 Collision handling

For duplicate generated slugs:

-   First record: `coogee`
-   Second record: `coogee-2`
-   Third record: `coogee-3`

The algorithm must be deterministic and safe under concurrent creation.
Application-level existence checks alone are not sufficient.

Recommended approach:

1.  Generate the candidate slug.
2.  Attempt to persist it.
3.  Rely on a unique database index as the final guard.
4.  If a uniqueness conflict occurs, retry with the next available
    suffix.
5.  Limit retries and raise a clear error if generation cannot complete.

Avoid a race-prone pattern that only checks `exists?` and then saves
without handling a unique-index conflict.

### 5.3 Manual slug edits

If manual slug editing is supported:

-   Validate format and length.
-   Check uniqueness.
-   Authorise the operation.
-   Create the old slug alias in the same transaction.
-   Update the current slug in the same transaction.
-   Record the actor and reason in the application's audit mechanism
    where available.
-   Ensure a failed update does not leave an alias pointing to an
    incorrect record.

Do not expose unrestricted slug editing to ordinary users unless that is
an explicit product decision.

### 5.4 Source name changes

Changing an organisation name, profile display name, training title or
tournament name must not change its slug automatically.

Example:

-   Name: `CBVA Coogee`
-   Slug: `cbva-coogee`
-   Updated name: `Coogee Beach Volleyball`
-   Slug remains: `cbva-coogee`

If an administrator explicitly chooses to change the slug to
`coogee-beach-volleyball`, retain `cbva-coogee` as an alias.

------------------------------------------------------------------------

## 6. Rails architecture

### 6.1 Standardise the existing Sluggable concern

Review and refactor `app/models/concerns/sluggable.rb`.

The concern should provide a consistent interface for:

-   Declaring the slug source attribute or generation method.
-   Generating a slug on creation when one is absent.
-   Normalising the candidate.
-   Handling collisions safely.
-   Validating canonical slug format.
-   Exposing `to_param`.
-   Resolving current slugs and aliases through a shared
    resolver/service.
-   Supporting explicit authorised slug changes through a service or
    domain operation.
-   Avoiding automatic regeneration when the source changes.

Illustrative usage only:

``` ruby
class Organisation < ApplicationRecord
  include Sluggable

  slug_source :name
end
```

The actual DSL should follow existing Rails conventions in this
repository. Do not copy this example blindly if the existing concern
uses a different pattern.

### 6.2 Keep responsibilities separated

Recommended responsibilities:

-   **Model concern:** slug attribute behaviour, validation and
    `to_param`.
-   **Slug generator:** normalisation and candidate generation.
-   **Slug change service:** authorised explicit changes and alias
    creation.
-   **Resource resolver:** resolve current slug, historical alias or
    legacy numeric ID.
-   **Controller:** authorisation and response handling.
-   **Serializer:** return both `id` and `slug`.

Avoid placing all slug history, route parsing, authorisation and
redirects inside a single model concern.

### 6.3 `to_param` is not sufficient

Overriding `to_param` changes the value used when Rails generates a path
from a model. It does not automatically make every controller resolve a
slug.

Every relevant controller lookup must be reviewed. For example, existing
code such as:

``` ruby
Organisation.find(params[:id])
```

will not find a record by slug. Replace it with a shared resolver or an
equivalent explicit lookup.

Do not make ad hoc, inconsistent lookup changes in each controller.

### 6.4 Shared resolver behaviour

The resolver should:

1.  Receive a resource class and route identifier.
2.  Detect whether the identifier is a legacy numeric ID according to a
    safe, documented rule.
3.  Resolve numeric IDs for backward compatibility.
4.  Resolve canonical slugs.
5.  Resolve historical aliases.
6.  Follow merge/canonical-record relationships if the domain supports
    them.
7.  Return the canonical ActiveRecord record.
8.  Preserve the existing not-found behaviour for unknown identifiers.
9.  Never bypass authorisation.

Do not assume that every all-numeric slug is impossible. Either reserve
numeric-only slugs during generation or define an unambiguous
route/identifier strategy. The simplest recommendation is to disallow
numeric-only slugs for resources that retain numeric-ID compatibility.

### 6.5 Nested resources

Nested routes require special attention.

Example:

`/api/v1/organisations/cbva-coogee/training_sessions/monday-training`

The parent and child must both resolve correctly. The controller must
also verify that the child belongs to the resolved parent. A valid child
slug under the wrong parent must not disclose or access a record outside
the requested parent scope.

### 6.6 Database constraints

For each slug-enabled table:

-   Add a slug column if missing.
-   Backfill existing records.
-   Add a unique index.
-   Add `NOT NULL` only after successful backfill and validation.
-   Consider a database check constraint for canonical format if
    consistent with the application's migration practices.
-   Ensure indexes match the intended uniqueness scope.

For large tables, use a deployment-safe approach: nullable column,
batched backfill, concurrent index where supported, then validation and
constraint tightening in a later migration.

------------------------------------------------------------------------

## 7. API contract

### 7.1 Response shape

During migration, return both ID and slug.

Example:

``` json
{
  "id": 123,
  "slug": "cbva-coogee",
  "name": "CBVA Coogee"
}
```

Do not remove IDs from response payloads as part of this issue. IDs
remain useful for relationship references, internal state and backward
compatibility.

### 7.2 Request paths

New frontend links should use slugs:

``` text
GET /api/v1/organisations/cbva-coogee
GET /api/v1/accounts/romalopes
GET /api/v1/tournaments/nbva-summer-classic-2026
```

Legacy numeric requests should continue to work:

``` text
GET /api/v1/organisations/123
```

### 7.3 Create and update requests

-   Clients should not be required to submit a slug when creating a
    record unless the resource explicitly supports user-selected
    usernames or slugs.
-   The API should generate slugs server-side.
-   A slug change must use an explicit, authorised operation or a
    clearly defined update contract.
-   Do not allow ordinary name updates to silently change the slug.
-   Validation errors should be consistent with existing API error
    formats.

### 7.4 Alias responses

When a request uses an old slug, the API should resolve it to the
canonical resource.

Choose one consistent behaviour:

-   Return the canonical resource directly, including its current slug;
    or
-   Return a redirect response where supported and safe for the
    API/client contract.

For JSON API clients, returning the canonical resource is often simpler
than relying on redirect handling. Document the chosen behaviour and
test it.

### 7.5 Search and list endpoints

List and search endpoints should return the slug for each resource.
Filtering and sorting should continue to use their existing semantics.
Do not make slug the only identifier in a list response.

### 7.6 Error behaviour

Test and document:

-   Unknown slug.
-   Unknown numeric ID.
-   Alias belonging to another resource type.
-   Alias to merged record.
-   Deleted or archived record.
-   Malformed slug.
-   Slug collision.
-   Unauthorised attempt to change a slug.

Do not reveal whether a private resource exists when the current
authorisation policy intentionally hides that information.

------------------------------------------------------------------------

## 8. Frontend implementation

The frontend should use slugs for user-facing navigation while retaining
IDs for internal relational and mutation workflows where appropriate.

### 8.1 Route migration

Update React Router paths for the selected resources.

Examples (confirm actual route structure during Phase 0):

``` text
/organisations/:slug
/accounts/:slug
/players/:slug
/coaches/:slug
/tournaments/:slug
/training-sessions/:slug
```

Do not assume the frontend route names must match API route names
exactly.

### 8.2 API client changes

Review API methods that currently accept an ID as a path identifier.

Update them to accept the public identifier (slug) for resource
retrieval. Keep ID-based methods where the endpoint is intentionally an
internal relationship operation or where backward compatibility requires
them.

Use clear parameter names such as `slug` or `identifier`, not `id`, when
the method accepts either form.

### 8.3 Links and navigation

Update:

-   Cards and list rows.
-   Profile links.
-   Organisation pages.
-   Training and tournament pages.
-   Search results.
-   Breadcrumbs.
-   Admin detail links.
-   Notifications and emails.
-   Saved links and PWA deep links.

Avoid constructing links from a display name in the frontend. Use the
canonical slug returned by the API.

### 8.4 Caches and query keys

Review React Query or equivalent cache keys. Decide whether cache
identity remains based on database ID while URL lookup uses slug. This
is often a sound approach because IDs are stable internally.

When a resource is renamed or its slug is explicitly changed:

-   Invalidate or update affected caches.
-   Ensure old route aliases still resolve.
-   Avoid duplicate cache entries for the same canonical resource where
    practical.

### 8.5 Legacy frontend routes

If old numeric frontend routes already exist, retain them during
migration. Resolve the resource and optionally navigate to its canonical
slug URL. Do not break bookmarked numeric URLs without an explicit
product decision.

------------------------------------------------------------------------

## 9. Security, privacy and authorisation

Slug-based URLs are not an authorisation mechanism. A difficult-to-guess
slug is not a substitute for permissions.

Requirements:

1.  Resolve the resource first, then apply existing authorisation rules.
2.  Preserve ownership and organisation membership checks.
3.  Preserve visibility rules for public, unlisted, internal and private
    resources.
4.  Apply parent-child ownership checks to nested routes.
5.  Do not expose email addresses, phone numbers, dates of birth or
    other private values in slugs.
6.  Do not use sequential IDs as the only security control today;
    existing authorisation must remain effective.
7.  Ensure alias resolution cannot cross resource types.
8.  Ensure merged profile aliases cannot grant access to a profile the
    requester could not otherwise access.
9.  Ensure slug-change endpoints are restricted to the correct roles.
10. Audit changes if the application has an existing audit-log
    mechanism.

------------------------------------------------------------------------

## 10. Implementation phases

Each phase should be completed, reviewed and tested before starting the
next. AI coding tools must inspect the actual repository and must not
invent model names, routes or endpoints.

### Phase 0 --- Full repository audit and implementation design

**Goal:** Establish the exact current implementation and produce a safe
dependency plan.

**Tasks:**

1.  Inspect API models, concerns and migrations.
2.  Inventory all current slug and public-slug implementations.
3.  Inspect routes and controller lookup patterns.
4.  Inspect serializers and response payloads.
5.  Inspect account, organisation, player and coach profile lifecycle.
6.  Inspect profile claim and merge behaviour.
7.  Inspect training, tournament and location resources.
8.  Inspect frontend routes, API clients and link construction.
9.  Identify email, notification, job and external link generation.
10. Identify resources that should not receive slugs.
11. Confirm route names and exact model names.
12. Produce a dependency map and phased migration proposal.

**Deliverables:**

-   Model/slug inventory.
-   Route/controller inventory.
-   Frontend ID-reference inventory.
-   External-link inventory.
-   Merge and alias dependency analysis.
-   Confirmed scope and implementation order.
-   Test plan.

**Acceptance criteria:**

-   No source code or database changes.
-   Every in-scope model is confirmed to exist.
-   Every in-scope route and controller is identified.
-   Current numeric-ID dependencies are documented.
-   Existing slug behaviour and risks are documented.
-   Any discrepancy between this plan and repository reality is
    reported.

**AI implementation prompt:**

> You are working on BeachVolleyballHub. Perform a read-only repository
> audit for GitHub issue #271, which aims to use stable slugs instead of
> numeric database IDs in public resource URLs.
>
> Repositories: - API: `romalopes/beachvolleyballhub_api` - Frontend:
> `romalopes/beachvolleyballhub_frontend`
>
> Do not modify files, generate migrations or implement anything in this
> phase.
>
> Inspect the actual source code. Identify all models, concerns,
> migrations, routes, controllers, serializers, frontend routes, API
> clients, links, email/notification links and tests relevant to slugs
> or ID-based URLs.
>
> Specifically inspect the existing `Sluggable` concern, existing
> slug-enabled models, Location slug migration and AssessmentSession
> `public_slug`. Determine how Accounts, Organisations, PlayerProfiles
> and CoachProfiles are created, claimed, merged and resolved. Verify
> whether profiles can exist without an Account.
>
> Produce: 1. A table of every relevant model and its current slug
> status. 2. A table of API routes and controller lookup behaviour. 3. A
> frontend inventory of ID-based URL construction. 4. A list of
> generated external links. 5. A list of merge/canonical-record
> behaviours that affect slug resolution. 6. A recommended
> implementation sequence and migration plan. 7. A list of unknowns and
> decisions requiring product-owner input.
>
> Do not assume names or routes from this specification are present.
> Cite exact file paths and relevant class/method names. Clearly
> distinguish verified facts from recommendations. Finish with a risk
> assessment and a proposed test matrix.

### Phase 1 --- Standardise the slug foundation

**Goal:** Establish one reusable and safe slug mechanism.

**Tasks:**

1.  Review the Phase 0 audit and agree on the common interface.
2.  Refactor the existing `Sluggable` concern without breaking existing
    models.
3.  Implement canonical normalisation.
4.  Generate a slug only when a new record needs one.
5.  Stop automatic slug regeneration when source attributes change.
6.  Implement deterministic collision handling.
7.  Add database uniqueness protection for each applicable table.
8.  Implement a shared resolver for current slugs, aliases and legacy
    numeric identifiers.
9.  Implement alias persistence or the selected history design.
10. Ensure `to_param` returns the canonical slug for slug-enabled
    records.
11. Add unit tests for generation, normalisation, collisions,
    immutability and aliases.
12. Migrate existing slug-enabled models to the standard behaviour.

**Acceptance criteria:**

-   Existing slugs do not unexpectedly change.
-   Changing a source name does not change the slug.
-   New records receive valid unique slugs.
-   Concurrent slug collisions are safely handled.
-   Database indexes prevent duplicate canonical slugs.
-   `to_param` returns the canonical slug.
-   Numeric lookup remains supported.
-   Existing models using the concern continue to pass tests.
-   AssessmentSession `public_slug` behaviour remains unchanged.

**AI implementation prompt:**

> Implement Phase 1 of the BeachVolleyballHub slug plan in the API
> repository only.
>
> First reread the Phase 0 audit and inspect the current source. Do not
> assume the illustrative DSL in the specification is the correct
> implementation.
>
> Standardise the existing slug concern and introduce the smallest
> coherent set of services needed for generation, resolution and alias
> management. Slugs must be generated on creation, normalised, unique at
> database level and stable when a name/title changes. Implement safe
> collision retry behaviour that handles database uniqueness conflicts.
>
> Preserve all existing slugs. Do not bulk-change existing URLs. Keep
> `AssessmentSession.public_slug` separate and unchanged.
>
> Implement the chosen legacy numeric-ID resolution strategy and
> historical alias resolution. Ensure aliases cannot collide with
> current slugs within the same resource type.
>
> Add or update migrations using the repository's migration conventions.
> Add comprehensive model, service and database tests.
>
> Do not yet migrate every resource or change the frontend. Keep the
> scope to the shared foundation and existing slug-enabled models
> identified in the audit.
>
> Run the relevant test suite and lint/type checks available in the
> repository. Report exact commands and results. Do not claim tests
> passed unless they were actually run. Summarise changed files,
> migration impact, compatibility risks and any remaining decisions.

### Phase 2 --- Account slugs

**Goal:** Introduce safe public Account identifiers.

**Tasks:**

1.  Confirm Account public identity and profile display-name rules.
2.  Add or standardise Account slug storage.
3.  Use an explicit public username if supported.
4.  If no username exists, use the approved public display-name
    fallback.
5.  Never derive a slug from email or email local-part.
6.  Handle duplicate names without exposing private information.
7.  Update Account serializers.
8.  Update Account show/update controller lookup.
9.  Preserve numeric-ID requests.
10. Add authorisation and privacy tests.
11. Update Account links only after API support is ready.

**Acceptance criteria:**

-   Every Account has a valid unique slug.
-   Email changes do not change the slug.
-   Display-name changes do not automatically change the slug.
-   Slugs contain no private contact data.
-   Both slug and legacy numeric lookup work.
-   Existing Account permissions remain unchanged.

**AI implementation prompt:**

> Implement Phase 2: Account slugs in the BeachVolleyballHub API.
>
> Inspect the actual Account, User, contact-detail and profile models,
> their serializers, controllers, routes and tests. Confirm which
> attribute is genuinely public and whether an explicit username feature
> already exists.
>
> Implement the agreed Account slug source. Never use the email address,
> email local-part, phone number or other private contact information as
> a slug source or collision suffix. If a public username does not
> exist, use only the product-owner-approved public display-name policy.
>
> Preserve stable slugs across email and display-name changes. Add
> database constraints and a safe backfill for existing Accounts. Return
> both `id` and `slug` in relevant API responses. Update Account lookup
> to resolve slugs, aliases and legacy numeric IDs using the shared
> resolver.
>
> Preserve existing authentication, ownership and authorisation
> behaviour. Do not change login identifiers or authentication flows as
> part of this work.
>
> Add tests for duplicate names, private-data non-disclosure, email
> changes, display-name changes, legacy numeric URLs, aliases,
> permissions and backfill. Run relevant tests and report exact results.

### Phase 3 --- Organisation slugs

**Goal:** Standardise Organisation URLs using stable slugs.

**Tasks:**

1.  Inspect current Organisation slug implementation and migration
    history.
2.  Preserve all current slugs.
3.  Remove automatic regeneration on name changes.
4.  Add alias support for explicit changes.
5.  Confirm uniqueness scope.
6.  Update Organisation controller lookup and routes.
7.  Update serializers.
8.  Check organisation hierarchy, memberships and ownership.
9.  Update nested routes and parent-child checks.
10. Backfill only records that lack a slug.

**Acceptance criteria:**

-   Existing Organisation URLs continue to resolve.
-   Name changes do not change the slug.
-   Explicit slug changes preserve the old URL as an alias.
-   Organisation permissions and membership checks remain unchanged.
-   Nested resources remain scoped to the correct Organisation.

**AI implementation prompt:**

> Implement Phase 3: Organisation slugs.
>
> Inspect the actual Organisation model, its existing `Sluggable`
> configuration, migrations, controllers, routes, serializers, nested
> resources and tests. Preserve every existing slug exactly unless a
> record is missing one.
>
> Standardise Organisation behaviour on the shared slug foundation. A
> change to an Organisation name must not regenerate its slug. Explicit
> slug changes must be authorised and create an alias transactionally.
>
> Update Organisation API lookup to support canonical slugs, aliases and
> legacy numeric IDs. Return both ID and slug. Verify nested routes and
> ensure a child resource cannot be accessed through an unrelated
> Organisation path.
>
> Preserve hierarchy, memberships, organisation ownership, verification
> status and all existing permissions.
>
> Add migration/backfill and regression tests. Do not alter unrelated
> resources. Run relevant tests and report exact commands and results.

### Phase 4 --- PlayerProfile and CoachProfile slugs

**Goal:** Give Player and Coach profiles stable public identifiers,
including profiles not yet claimed by an Account.

**Tasks:**

1.  Confirm actual profile models and their lifecycle.
2.  Confirm how unclaimed profiles are represented.
3.  Select a public profile-name source.
4.  Add slugs independently of Account linkage.
5.  Handle duplicate names safely.
6.  Update serializers and controllers.
7.  Preserve profile claim and invitation behaviour.
8.  Integrate slug aliases with profile merge/canonical-record
    behaviour.
9.  Ensure historical profile URLs resolve to the surviving canonical
    profile.
10. Preserve assessments, training participation, comments, ownership
    and history.
11. Test privacy and visibility policies.

**Acceptance criteria:**

-   Claimed and unclaimed profiles have valid unique slugs.
-   Creating or claiming an Account does not unexpectedly change the
    profile slug.
-   Duplicate names are handled without private data.
-   Merging profiles preserves old URLs.
-   Alias resolution returns the canonical profile.
-   Existing permissions and profile ownership rules remain intact.

**AI implementation prompt:**

> Implement Phase 4: PlayerProfile and CoachProfile slugs.
>
> Inspect the real profile models, associations, controllers,
> serializers, routes, claim/invitation workflows and merge services. Do
> not assume profiles are Account-owned or independently persisted;
> verify the actual domain model.
>
> The required product behaviour is that profiles may be created before
> the person claims or registers an Account. Therefore, design slug
> generation so it does not require an Account to exist. Use only an
> approved public profile name and never use private contact details to
> resolve duplicate names.
>
> Integrate slug aliases with the existing merge/canonical-profile
> mechanism. When a profile is merged, every old slug must resolve to
> the canonical surviving profile without transferring or exposing
> permissions incorrectly. Preserve assessments, training participation,
> comments, history, ownership and other relationships according to
> existing merge rules.
>
> Return both ID and slug. Support legacy numeric IDs and aliases.
> Preserve claim, invitation and authorisation behaviour.
>
> Add tests for unclaimed profiles, claimed profiles, duplicate names,
> profile claims, profile merges, old URL resolution, permissions,
> private data and associated-record preservation. Run relevant tests
> and report exact results.

### Phase 5 --- TrainingSession and Tournament slugs

**Goal:** Make training sessions and tournaments accessible through
readable stable URLs.

**Tasks:**

1.  Confirm actual model and route names.
2.  Confirm slug source (`title`, `name` or another approved field).
3.  Determine whether uniqueness is global per table or scoped to an
    organisation.
4.  Prefer global uniqueness per table for simpler public resolution
    unless there is a strong existing domain reason otherwise.
5.  Add columns and backfill.
6.  Update controllers, routes and serializers.
7.  Preserve organisation, group, location, coach and participant
    associations.
8.  Review nested resources.
9.  Update notification and email links.
10. Test visibility and access restrictions.

**Acceptance criteria:**

-   Every in-scope record has a unique stable slug.
-   Date/time changes do not change a slug.
-   Title/name changes do not change a slug.
-   Slug and numeric lookup work.
-   Existing access and visibility rules remain unchanged.
-   Generated links use canonical slugs.

**AI implementation prompt:**

> Implement Phase 5: slugs for the actual TrainingSession and Tournament
> models identified in the audit.
>
> Confirm exact model names, route names, source attributes and API
> contracts before changing code. Do not create duplicate models or
> routes based on naming assumptions.
>
> Add stable slugs, safe backfills, database uniqueness constraints,
> serializer fields and shared-resolver lookup. Preserve numeric-ID
> compatibility.
>
> Training sessions and tournaments have important associations.
> Preserve organisation, group, location, coach, participants,
> schedules, registrations and any existing visibility/permission rules.
> Do not derive slugs from mutable dates or times. Name/title changes
> must not automatically change the slug.
>
> Update nested routes, generated links, email/notification links and
> relevant tests. Ensure a nested child cannot be resolved outside its
> authorised parent scope.
>
> Run relevant tests and report exact results, migration considerations
> and any routes that could not be migrated safely.

### Phase 6 --- Remaining approved resources

**Goal:** Apply the common slug pattern to other resources only where
independent URLs are useful.

Candidate resources include Location, Group, TrainingTemplate,
TrainingSeries, Court, Analysis, Skill, Drill, Discipline and
VideoCategory. Phase 0 must confirm which exist and which should be
included.

**Tasks:**

1.  Confirm resource existence and independent URL requirement.
2.  Classify public, authenticated, private and internal resources.
3.  Standardise existing slug implementations.
4.  Add slugs only to approved resources.
5.  Add indexes and backfills.
6.  Update controllers, serializers and routes.
7.  Preserve special-purpose identifiers such as AssessmentSession
    `public_slug`.
8.  Test visibility and authorisation.

**Acceptance criteria:**

-   Only approved first-class resources receive slugs.
-   Existing slug values are preserved.
-   Internal join/workflow records are not given unnecessary public
    identifiers.
-   Special sharing identifiers remain separate.
-   All migrated resources support aliases and numeric compatibility.

**AI implementation prompt:**

> Implement Phase 6: migrate the remaining approved slug-enabled
> resources identified in the Phase 0 inventory.
>
> Work from the confirmed inventory; do not add slugs to every table
> indiscriminately. Prioritise resources with independent user-facing
> detail pages or public links. Exclude join tables, private workflow
> records and internal-only records unless the audit establishes a
> concrete need.
>
> Standardise existing implementations for Location, Skill, Drill,
> Discipline and VideoCategory where applicable. Evaluate Group,
> TrainingTemplate, TrainingSeries, Court and Analysis only if those
> models exist and are in approved scope.
>
> Preserve current slugs and special-purpose identifiers. In particular,
> do not repurpose or break AssessmentSession `public_slug`.
>
> Add safe backfills, unique indexes, resolver support, serializer
> fields and tests. Preserve resource visibility and authorisation.
> Report each resource migrated and each one intentionally excluded,
> with reasons.

### Phase 7 --- API-wide compatibility and frontend migration

**Goal:** Make slugs the canonical user-facing URL identifier across the
product.

**Tasks:**

1.  Update API routes and controllers for all approved resources.
2.  Return both ID and slug consistently.
3.  Keep legacy numeric API requests working.
4.  Update frontend route parameters from ID to slug.
5.  Update API client methods.
6.  Update cards, lists, breadcrumbs and search results.
7.  Update profile and organisation links.
8.  Update training and tournament links.
9.  Update notifications, emails and background jobs.
10. Update saved links and PWA deep links.
11. Review cache keys and invalidation.
12. Ensure all frontend navigation uses API-provided slugs rather than
    generating slugs locally.
13. Add end-to-end tests.

**Acceptance criteria:**

-   New frontend navigation uses slugs.
-   Existing numeric URLs still work.
-   API responses consistently contain both ID and slug.
-   No frontend component derives a canonical slug from a name.
-   Emails and notifications use canonical slugs.
-   Cache and deep-link behaviour is correct.
-   All relevant end-to-end tests pass.

**AI implementation prompt:**

> Implement Phase 7 across the BeachVolleyballHub API and frontend
> repositories.
>
> Read the completed API phases and Phase 0 inventory first. Confirm the
> actual React Router setup, API client structure, serializers and URL
> patterns.
>
> Make slugs the canonical identifier for user-facing navigation for all
> approved resources. Update route definitions, detail-page loading, API
> service methods, cards, lists, breadcrumbs, search results,
> organisation/profile/training/tournament links, notifications, email
> links and PWA deep links.
>
> Use the slug returned by the API. Do not generate slugs in React from
> display names. Keep database IDs for internal relationships, mutation
> payloads and cache identity where appropriate.
>
> Keep legacy numeric routes and API requests working. If an old numeric
> frontend URL is visited, resolve it and navigate to the canonical slug
> URL only if this is consistent with the current routing architecture.
>
> Review cache keys and invalidation so a resource is not treated as two
> separate entities merely because it was reached through an alias and a
> canonical slug.
>
> Add or update frontend tests and API integration tests. Run the
> available test, lint, build and type-check commands in both
> repositories. Report exact commands and outcomes.

### Phase 8 --- Backfill, deployment and rollout

**Goal:** Deploy the feature safely without breaking production links or
existing clients.

**Tasks:**

1.  Prepare migration order and rollback plan.
2.  Deploy nullable slug columns first where required.
3.  Backfill in batches.
4.  Report duplicate/collision counts.
5.  Verify every in-scope record has a valid slug.
6.  Add or validate unique indexes.
7.  Tighten null constraints only after verification.
8.  Deploy API compatibility before switching frontend links.
9.  Deploy frontend slug navigation.
10. Monitor 404s, resolver failures and database uniqueness errors.
11. Keep numeric compatibility during the rollout.
12. Document how to roll back frontend navigation without losing
    generated slugs or aliases.

**Acceptance criteria:**

-   All in-scope production records have valid unique slugs.
-   Existing slugs are not unexpectedly rewritten.
-   API deploy is backward-compatible.
-   Frontend can be rolled back independently.
-   Numeric links still resolve.
-   Alias resolution works.
-   Monitoring shows no unexpected increase in 404s or errors.

**AI implementation prompt:**

> Prepare and implement Phase 8 deployment support for the slug
> migration.
>
> Do not run production migrations or deploy anything unless explicitly
> authorised. First inspect all migrations, database size assumptions,
> deployment configuration and existing release procedures.
>
> Produce a safe deployment sequence for nullable columns, batched
> backfill, uniqueness indexes and later NOT NULL constraints. Make the
> backfill idempotent and safe to resume. Preserve all existing
> non-empty slugs. Provide a report of missing values, collisions and
> records that cannot be assigned automatically.
>
> Ensure API compatibility is deployed before frontend slug navigation.
> Keep numeric-ID support throughout the rollout. Provide verification
> queries or Rails tasks, staging checks, monitoring recommendations and
> rollback instructions.
>
> Do not recommend destructive rollback of generated slugs or alias
> history. Separate application rollback from schema/data rollback.
>
> Include exact commands, expected outputs and operational checkpoints.
> Do not claim that production data has been inspected or changed unless
> the tools actually performed those operations.

### Phase 9 --- Final security, regression and consistency audit

**Goal:** Verify the complete feature across the API and frontend.

**Tasks:**

1.  Audit every slug-enabled resource.
2.  Verify uniqueness at database level.
3.  Verify current slug and alias resolution.
4.  Verify numeric compatibility.
5.  Verify profile merge behaviour.
6.  Verify authorisation and visibility.
7.  Verify nested parent-child scoping.
8.  Verify no private data is encoded in slugs.
9.  Verify all generated links use canonical slugs.
10. Verify no frontend-generated slug logic remains.
11. Verify AssessmentSession `public_slug` behaviour.
12. Verify migration and rollback documentation.
13. Run full API and frontend tests, lint and build.
14. Produce a final implementation report.

**Acceptance criteria:**

-   All in-scope resources are covered.
-   No unexpected slug changes occurred.
-   All legacy links resolve as designed.
-   All aliases resolve to the correct canonical record.
-   Profile merges preserve URL resolution.
-   Permissions and visibility are unchanged.
-   No private information is exposed.
-   Full relevant test suites and builds pass.

**AI implementation prompt:**

> Perform Phase 9: final end-to-end audit of the slug implementation for
> BeachVolleyballHub.
>
> Inspect both repositories and compare the implementation against issue
> #271, the Phase 0 audit and the approved decisions.
>
> Do not make broad refactors. First produce findings; only fix clear,
> in-scope defects after identifying them and explaining the change.
>
> Verify every slug-enabled model, database unique index, backfill,
> controller resolver, alias path, legacy numeric path, serializer,
> frontend route, API client, generated email/notification link and PWA
> deep link.
>
> Pay particular attention to profile claim/merge behaviour, canonical
> records, nested resource scoping, organisation permissions, resource
> visibility and AssessmentSession `public_slug`.
>
> Search for any remaining frontend code that creates slugs from names
> or any controller that assumes a slug is a numeric ID. Verify that no
> private data is used in slug generation.
>
> Run all relevant API and frontend tests, lint, type checks and
> production builds available in the repositories. Report exact commands
> and outcomes. Produce a final checklist of completed requirements,
> known limitations, migration status and any follow-up issues. Never
> report a test or deployment as successful unless it was actually
> executed and verified.

------------------------------------------------------------------------

## 11. Test strategy

### 11.1 Slug generator tests

-   Lowercase conversion.
-   Spaces to hyphens.
-   Accent transliteration.
-   Punctuation handling.
-   Empty or unusable source value.
-   Maximum length.
-   Reserved words.
-   Numeric-only slug policy.
-   Duplicate suffix generation.
-   Concurrent uniqueness conflict retry.
-   Stable slug after source change.

### 11.2 Model and database tests

-   New record receives slug.
-   Existing slug is preserved.
-   Unique index prevents duplicates.
-   Null constraint is applied only after backfill.
-   Explicit slug change creates alias.
-   Failed slug change rolls back alias creation.
-   Alias cannot conflict with another record's canonical slug.

### 11.3 Resolver and controller tests

-   Canonical slug lookup.
-   Historical alias lookup.
-   Legacy numeric lookup.
-   Unknown identifier returns expected error.
-   Numeric-only slug ambiguity is prevented.
-   Nested parent-child mismatch is rejected.
-   Alias resolves to canonical merged profile.
-   Authorisation is checked after resolution.

### 11.4 Domain-specific tests

**Account** - Email change does not change slug. - Slug contains no
email information. - Display-name change does not change slug. -
Duplicate display names are handled.

**Organisation** - Existing slug remains unchanged. - Name change does
not regenerate slug. - Explicit slug change preserves alias. -
Membership and hierarchy checks remain intact.

**Player and Coach** - Unclaimed profiles receive slugs. - Claiming a
profile does not unexpectedly change slug. - Duplicate names are
handled. - Merged profile aliases resolve to canonical profile. -
Related assessments and training history remain available under existing
rules.

**Training and Tournament** - Date/time changes do not change slug. -
Title/name changes do not change slug. - Visibility and organisation
scope remain intact.

### 11.5 Frontend tests

-   Slug routes load the correct resource.
-   Legacy numeric routes continue to work.
-   Links use API-provided slugs.
-   Alias routes resolve correctly.
-   Search results navigate correctly.
-   Cache keys do not duplicate canonical resources.
-   PWA deep links work.
-   Email/notification URLs open the correct page.

------------------------------------------------------------------------

## 12. Migration and deployment strategy

Use an expand-and-contract rollout.

### Step A --- Expand

-   Add nullable slug columns to tables that need them.
-   Add alias storage.
-   Deploy code that can read both numeric IDs and slugs.
-   Continue to generate or backfill slugs without changing existing
    values.

### Step B --- Backfill

-   Run an idempotent batch process.
-   Record counts of processed, skipped and failed records.
-   Detect collisions.
-   Preserve all existing valid slugs.
-   Manually review ambiguous or unusable records.

### Step C --- Enforce

-   Verify no missing slugs remain.
-   Add unique indexes.
-   Add NOT NULL constraints where appropriate.
-   Verify database constraints in staging before production.

### Step D --- Switch clients

-   Deploy frontend routes that use slugs.
-   Update email and notification links.
-   Keep numeric routes operational.
-   Monitor errors and legacy traffic.

### Step E --- Stabilise

-   Review 404 rates.
-   Review alias resolution.
-   Review unique constraint errors.
-   Review logs for numeric-ID traffic.
-   Do not remove numeric compatibility without a separate explicit
    deprecation decision.

### Rollback principles

-   Frontend can be rolled back to numeric links while the API accepts
    both.
-   Do not remove generated slugs during application rollback.
-   Do not delete alias history during application rollback.
-   Schema rollback should be considered separately and should not
    destroy production URL history.
-   Any destructive data operation requires explicit approval and a
    verified backup.

------------------------------------------------------------------------

## 13. Operational and product considerations

### 13.1 Slug changes and redirects

When a slug changes, the old slug should continue to resolve. For
browser-facing pages, the frontend may redirect to the canonical URL.
For API requests, the API may return the canonical record with its
current slug.

### 13.2 Deleted resources

Do not recycle a historical slug for an unrelated record if it could
cause an old link to display the wrong content. Follow the existing
soft-delete/archive policy. If hard deletion is supported, decide
whether aliases are retained as tombstones or removed according to
privacy and retention requirements.

### 13.3 Merged resources

For merged profiles, old canonical slugs and aliases should resolve to
the surviving record. Ensure the resolver follows the application's
canonical-record relationship safely and avoids cycles.

### 13.4 Analytics and observability

Where available, record:

-   Slug lookup success/failure.
-   Alias lookup count.
-   Legacy numeric lookup count.
-   Invalid slug attempts.
-   Unique constraint conflicts.
-   Resolver errors.

Avoid logging private data or unnecessary personal details.

### 13.5 Documentation

Update:

-   API documentation.
-   Frontend route documentation.
-   Developer onboarding documentation.
-   Migration/runbook documentation.
-   Any integration documentation that describes numeric resource paths.

------------------------------------------------------------------------

## 14. Completion checklist

### Architecture

-   [ ] Phase 0 audit completed.
-   [ ] Slug source policy agreed for every resource.
-   [ ] Slug format and uniqueness scope documented.
-   [ ] Alias strategy implemented.
-   [ ] Legacy numeric compatibility implemented.
-   [ ] Resolver architecture standardised.

### API and database

-   [ ] Existing slug concern standardised.
-   [ ] Existing slugs preserved.
-   [ ] Database unique indexes in place.
-   [ ] Backfill is idempotent.
-   [ ] Account slug policy avoids private information.
-   [ ] Organisation slugs are stable.
-   [ ] Player and Coach profiles support unclaimed records.
-   [ ] Merge aliases resolve to canonical records.
-   [ ] Training and Tournament slugs implemented.
-   [ ] Other approved resources migrated.
-   [ ] AssessmentSession `public_slug` remains separate.
-   [ ] Serializers return both ID and slug.
-   [ ] Controllers resolve slugs and numeric IDs.
-   [ ] Nested resource scoping is tested.

### Frontend

-   [ ] React Router uses slugs for approved resources.
-   [ ] API clients accept slugs where appropriate.
-   [ ] Links use API-provided slugs.
-   [ ] Search and list navigation updated.
-   [ ] Emails and notifications updated.
-   [ ] PWA deep links updated.
-   [ ] Legacy numeric routes remain supported.
-   [ ] Cache behaviour verified.

### Security and quality

-   [ ] Authorisation regression tests pass.
-   [ ] Visibility regression tests pass.
-   [ ] No private data appears in slugs.
-   [ ] Alias collisions are prevented.
-   [ ] Profile merge behaviour is verified.
-   [ ] API test suite passes.
-   [ ] Frontend tests pass.
-   [ ] Lint/type checks pass.
-   [ ] Production builds pass.
-   [ ] Staging migration verified.
-   [ ] Rollback procedure documented.
-   [ ] Monitoring reviewed after deployment.

------------------------------------------------------------------------

## 15. Recommended implementation order

The recommended order is:

1.  Phase 0 --- audit both repositories.
2.  Confirm the decisions in Section 4.
3.  Phase 1 --- shared slug foundation.
4.  Phase 2 --- Account.
5.  Phase 3 --- Organisation.
6.  Phase 4 --- PlayerProfile and CoachProfile.
7.  Phase 5 --- TrainingSession and Tournament.
8.  Phase 6 --- remaining approved resources.
9.  Phase 7 --- API and frontend migration.
10. Phase 8 --- production backfill and rollout.
11. Phase 9 --- final audit.

Do not start with a broad migration that adds slug columns to every
table. Establish the shared resolver and compatibility approach first,
then migrate resources in controlled groups.

## 16. Final recommendation

Treat issue #271 as a cross-application resource identity and URL
compatibility project.

The most important design choices are stable slugs, alias history,
legacy numeric compatibility, safe Account identity, independent profile
slugs, and merge-aware resolution. These decisions prevent broken links
and reduce the risk of introducing subtle authorisation or
data-integrity regressions.

The first coding task should be Phase 0. The AI coding tool should
inspect both repositories and return a verified inventory before
changing code. Subsequent prompts should be run sequentially, with human
review and test verification between phases.
