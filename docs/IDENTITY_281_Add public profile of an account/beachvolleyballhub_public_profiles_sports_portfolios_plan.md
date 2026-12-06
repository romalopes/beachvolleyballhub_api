# BeachVolleyballHub --- Public Profiles & Sports Portfolios

## Suggested implementation plan

**Status:** Planning proposal --- not an approved technical
specification\
**Repositories:** - API:
https://github.com/romalopes/beachvolleyballhub_api - Frontend:
https://github.com/romalopes/beachvolleyballhub_frontend

------------------------------------------------------------------------

## 1. Purpose and implementation philosophy

This document proposes a phased implementation for public Account
profiles and sports portfolios in BeachVolleyballHub (BVBH).

**This is a suggested implementation, not a mandatory blueprint.** The
AI coding agent (IA agent) must first inspect both repositories,
understand the current domain model and conventions, and identify
inconsistencies, duplicated functionality, existing components, and
better-fitting architectural choices. It is explicitly authorised---and
expected---to recommend changes to this plan when repository evidence
supports them.

The agent must not create every proposed model, controller, service,
route, or component just because it appears below. Names and structures
are illustrative. Reuse existing functionality wherever appropriate,
avoid duplicate sources of truth, and explain material deviations before
implementing them. Prefer the smallest coherent change that satisfies
the product requirements.

### Core engineering rules

1.  Audit before coding. Read the relevant models, migrations,
    controllers, serializers, policies, routes, frontend pages, API
    client, tests, and media handling.
2.  Reuse existing domain records. Do not create duplicate tournament,
    organisation, training-session, assessment, team, account, or media
    records.
3.  Keep the Account as the public identity. PlayerProfile and
    CoachProfile remain distinct role/domain profiles associated with an
    Account.
4.  An Account may have multiple PlayerProfiles and multiple
    CoachProfiles. Do not assume a one-to-one relationship. Discover
    existing rules for selecting a primary profile and presenting
    multiple profiles.
5.  Enforce privacy in the Rails API. Never send private information to
    the browser and rely on React to hide it.
6.  Distinguish official BVBH records from manually
    entered/self-reported history.
7.  Keep this feature compatible with existing Friends/Followers
    decisions and the current visual system.
8.  Build incrementally, with tests and reviewable commits/changes after
    each phase.
9.  Do not implement deferred approval or official-record creation
    workflows in this project.

------------------------------------------------------------------------

## 2. Product vision and scope

Each Account has one public-facing identity page, accessible to
logged-out visitors when the relevant information is public. That page
brings together the Account's profile, player and/or coach information,
sports history, media, and selected public details.

The public page is a **single page with tabs**. It is not a collection
of separate public applications or unrelated pages.

### 2.1 Public page and tabs

The default tab is **Profile**. Proposed tabs:

1.  **Profile** --- public identity and introductory information;
    first/default view.
2.  **Dashboard** --- an overview of visible sporting activity and
    achievements.
3.  **Player** --- player portfolio, shown when the Account has one or
    more PlayerProfiles.
4.  **Coach** --- coaching portfolio, shown when the Account has one or
    more CoachProfiles.
5.  **Photos** --- public photo gallery.
6.  **Videos** --- public video gallery.
7.  **About** --- additional public information.

Tabs should change the content within the same public Account page and
retain the same Account identity and URL. Desktop can use a horizontal
tab bar. Mobile should use a compact, horizontally scrollable tab strip
or another accessible responsive pattern. Do not navigate to a separate
public application for each tab.

The exact tab names, grouping, and whether some tabs should be combined
are open to repository-aware UX review, provided the single-page/tab
experience and Profile-first behaviour are preserved.

### 2.2 Public profile header

Potential content: - Main profile photo. - Optional cover image. -
Display name and username. - Account slug. - Short
biography/introduction. - Public location, if enabled by the Account's
location privacy settings. - Player and Coach role indicators, where
applicable. - Relevant player skill level, where appropriate and
visible. - Social context such as friend/follower counts, if supported
by the existing social feature. - Add Friend, Follow, and Share actions,
subject to the existing social rules.

There must be one public identity per Account, even if it has multiple
PlayerProfiles and/or CoachProfiles.

### 2.3 Player portfolio

Show this tab only when the Account has at least one PlayerProfile. It
should accommodate multiple profiles without assuming one profile per
Account.

Potential sections: - Tournament history, including historical/manual
entries. - Tournament category and result/position where provided. -
Permanent teams. - Temporary partnerships created for a specific
tournament. - Current and previous organisations, clubs, or academies. -
Achievements, medals, awards, and milestones. - Training history from
both official BVBH training sessions and manual historical entries. -
Upcoming competitions or planned participation. - Relevant player photos
and videos, where useful.

Historical entries may predate the user's BVBH account. Manual entries
must be visibly labelled **"Self-reported --- Not official"** (or an
equivalent concise label). Existing official BVBH records must be reused
and must not be copied into new manual-history tables.

### 2.4 Coach portfolio

Show this tab only when the Account has at least one CoachProfile.

Potential sections: - Coaching experience, including experience before
BVBH. - Current and previous organisations. - Teams coached. - Players
coached, only where the relationship and the player's visibility rules
permit disclosure. - Official and historical training
activities/sessions conducted. - Qualifications and certifications. -
Coaching achievements. - Relevant coaching photos and videos.

Manual coach-history entries must be labelled as self-reported/not
official unless they are existing official BVBH records.

### 2.5 Dashboard

The Dashboard aggregates information from existing domain models and
portfolio entries. It must not become a competing source of truth.

Player-oriented information may include: - Current calculated skill
level and its source, if public. - Tournament participation and
results. - Achievements. - Training activity. - Teams and
partnerships. - Activity over time.

Coach-oriented information may include: - Coaching experience. - Teams
coached. - Players coached, subject to privacy. - Training sessions
conducted. - Organisations. - Qualifications and achievements.

For Accounts with both PlayerProfile(s) and CoachProfile(s), consider a
Player/Coach view selector or clear role-specific dashboard sections. If
only one role exists, do not show a redundant selector.

Dashboard statistics must be computed from records the current visitor
is allowed to see. Do not reveal hidden records indirectly through
totals, charts, counts, date ranges, or empty-state wording. Where
useful, distinguish official and self-reported totals (for example, "8
official · 16 self-reported").

### 2.6 Photos and videos

Photos may include tournament, training, team, achievement, and other
sports-related images. Potential capabilities: - Albums or categories. -
Caption/description and date. - Featured photo. - Per-item visibility.

Videos may include match highlights, training, technical demonstrations,
and tournament performances. Potential metadata: - Title and
description. - Date. - Category. - Visibility. - Existing video
provider/storage references, if present.

Audit existing ActiveStorage and planned Cloudflare R2 integration
before creating new storage abstractions. Do not assume all videos
should be uploaded directly to ActiveStorage; inspect current
infrastructure and existing conventions first.

### 2.7 About information

Potential optional fields: - Biography. - Nationality. - Origin and
current location, using the existing User Locations design and privacy
rules. - Playing position. - Languages. - Years of experience. -
Website. - Other useful sporting details.

Do not duplicate private contact details. Email, phone, addresses, and
other sensitive account data must remain private unless an explicit
existing product requirement and safe visibility model says otherwise.
Each appropriate field should have a visibility rule.

------------------------------------------------------------------------

## 3. Privacy and access rules

Use the following visibility levels as the initial product baseline:

-   **Public:** visible to everyone, including logged-out visitors.
-   **Friends:** visible only to accepted friends.
-   **Private:** visible only to the Account owner.

The final design should support visibility at appropriate levels, such
as: - Profile fields/sections. - Portfolio entries. - Photos and
videos. - Location information. - Potentially selected dashboard data.

Avoid a large number of unrelated booleans scattered across models if a
coherent visibility-settings design can express the rules. However, do
not add a generic privacy framework if a simpler existing mechanism
already satisfies the requirement.

### 3.1 Important social rules

-   Following an Account does **not** grant access to Friends-only
    content.
-   Only accepted friends count as friends for visibility purposes.
-   Blocked Accounts must not bypass privacy restrictions.
-   Use the existing Friends/Followers feature and its established
    rules; do not implement a second social graph.
-   Silence affects notifications only; it does not change content
    visibility.
-   Existing friendship-request rules, including retry after a declined
    request only after 30 days, remain governed by the social feature.

### 3.2 API enforcement

The Rails API is the security boundary: - Resolve the current viewer
(including anonymous visitors). - Apply visibility rules before
serialisation. - Exclude inaccessible records and fields from
responses. - Do not return hidden records with a frontend flag such as
`visible: false`. - Avoid leaking hidden data via counts, aggregates,
nested associations, search results, pagination metadata, or error
messages. - Apply the same rules to direct endpoints, nested resources,
media URLs, and cached responses. - Ensure private media cannot be
fetched simply by guessing an attachment URL. - Consider cache variation
by viewer/permission context. Do not publicly cache personalised
Friends-only responses.

### 3.3 Owner management

The Account owner needs private interfaces to: - Edit public profile
details and images. - Manage player and coach portfolio entries. -
Manage photos and videos. - Set field, section, and entry visibility. -
Preview the public view where feasible.

Suggested routes are illustrative: - `/my/profile` - `/my/portfolio` -
`/my/profile/privacy`

The agent should reuse existing account settings/profile-editing
patterns if present rather than introducing redundant navigation.

------------------------------------------------------------------------

## 4. URL and navigation proposal

Suggested public URL:

`/profiles/:slug`

Example:

`https://beachvolleyballhub.com/profiles/anderson-lopes`

Use the Account slug as the canonical public identity, not a
PlayerProfile or CoachProfile ID/slug. Confirm current slug constraints,
uniqueness, reserved words, redirects, and route conventions during the
audit.

Potential entry points: - Direct URL and shared links. - Player and
Coach directories. - Tournament participant lists. - Training-session
participants. - Team and organisation pages. - Friends and Followers
lists. - Public names/photos throughout the application. - QR codes or
share actions.

Preserve existing PlayerDetail, CoachDetail, AccountDetail, and
admin/catalogue workflows. Do not replace or redirect them blindly.
Determine which existing screens are public discovery pages, owner
pages, or administrative detail pages, and connect them to the new
Account public page only where it is appropriate.

------------------------------------------------------------------------

## 5. Suggested architecture (subject to repository audit)

The following is a **conceptual architecture**, not a prescribed file
list. The agent must map the requirements onto the actual Rails and
React structures. Existing models, serializers, services, components,
and routes may already solve some of these needs.

### 5.1 Backend responsibilities

Possible logical responsibilities:

  ----------------------------------------------------------------------------
  Responsibility          Possible implementation      Notes
  ----------------------- ---------------------------- -----------------------
  Public identity         Account plus an associated   Add a new model only if
                          public-profile record, or    there is a genuine
                          existing Account fields      domain boundary

  Visibility              Existing policy/settings     Avoid scattered flags
  configuration           pattern or a                 and duplicate privacy
                          visibility-settings model    logic

  Public data assembly    Presenter/serializer/query   Return only data
                          object                       permitted for the
                                                       viewer

  Dashboard aggregation   Query/service object         Aggregate existing
                                                       records; do not
                                                       duplicate them

  Permission resolution   Policy/service/helper        Centralise and test
                                                       visibility decisions

  Manual sports history   Focused portfolio models or  Separate self-reported
                          existing extensible history  data from official
                          structure                    records

  Media                   Existing ActiveStorage/media Audit R2/video support
                          models                       before changes
  ----------------------------------------------------------------------------

Potential names for discussion only: - `AccountPublicProfile` -
`ProfileVisibilitySetting` - `PublicProfilePresenter` -
`PublicProfileDashboard` - `ProfileVisibilityResolver` -
`PublicProfilePolicy`

Do not create these names automatically. A dedicated
`AccountPublicProfile` may be useful for profile-specific fields, but it
may be unnecessary if Account already owns the relevant attributes or an
existing profile/settings model is suitable.

### 5.2 Manual portfolio data

Possible logical record types include: - Player tournament history. -
Player team/partnership history. - Player organisation history. - Player
achievements. - Player manual training entries. - Player upcoming
competitions. - Coach experience. - Coach qualifications. - Coach
achievements. - Coach organisation/team history.

These are conceptual categories, not a requirement to create one table
per bullet. The agent should evaluate: - Existing models that can be
referenced. - Whether a shared history/achievement structure is
appropriate. - Whether polymorphic associations would add complexity or
provide real value. - Whether each record needs dates, organisation/team
references, notes, source, visibility, and ownership. - How to support
temporary tournament partnerships without misrepresenting them as
permanent teams. - How to associate records with one of multiple
PlayerProfiles or CoachProfiles. - Whether Account ownership or
role-profile ownership is the correct domain boundary.

For manually entered history, store enough provenance to distinguish it
from official records. Do not imply that self-reported information has
been verified.

### 5.3 Existing official records

Before proposing new tables or endpoints, audit the existing models
for: - Tournaments and tournament participation/results. - Teams and
partnerships. - Organisations and memberships/affiliations. - Training
sessions and participants. - Assessments and calculated skill levels. -
Coach-to-team/player relationships. - Achievements or qualifications, if
any. - Media attachments.

For example, reuse the existing `TrainingSessionParticipant`
relationship to show official player training history. Do not copy
official training sessions into a manual `PlayerTrainingEntry` table.
The public presenter may combine official and manual entries into one
timeline while retaining source labels.

The skill-level display must use the existing
calculation/source-of-truth rules. Do not recalculate or store a second
skill level as part of the public profile feature.

### 5.4 API shape (illustrative)

Possible read endpoints: - `GET /api/v1/public_profiles/:slug` ---
public profile header and tab metadata. -
`GET /api/v1/public_profiles/:slug/dashboard` --- visible dashboard
data. - `GET /api/v1/public_profiles/:slug/player` --- player portfolio,
if present. - `GET /api/v1/public_profiles/:slug/coach` --- coach
portfolio, if present. - `GET /api/v1/public_profiles/:slug/photos` -
`GET /api/v1/public_profiles/:slug/videos` -
`GET /api/v1/public_profiles/:slug/about`

Possible owner endpoints: - `GET /api/v1/me/public_profile` -
`PATCH /api/v1/me/public_profile` - Owner CRUD endpoints for portfolio
entries and media. - `GET /api/v1/me/public_profile/privacy` -
`PATCH /api/v1/me/public_profile/privacy`

These routes are suggestions only. The agent must reconcile them with
existing `/api/v1/accounts/:id`, `/api/v1/me`, resource routes,
authentication, serializers, pagination, and API versioning conventions.
It may be better to extend an existing Account endpoint than to create a
parallel `public_profiles` resource.

### 5.5 Frontend responsibilities

Possible logical components: - Public profile page/container. - Profile
header. - Tab navigation and tab panels. - Dashboard overview. - Player
portfolio sections. - Coach portfolio sections. - Photo/video
galleries. - Self-reported record indicator. - Owner profile editor. -
Portfolio entry forms. - Visibility editor and public preview.

Potential filenames are not prescriptive. Reuse existing design-system
components, page layouts, form patterns, hooks, API client conventions,
and navigation. Keep tab content modular, but do not over-fragment the
implementation into many tiny components without a clear benefit.

### 5.6 Multiple role profiles

An Account can have multiple PlayerProfiles and CoachProfiles. This
affects: - Which skill level is displayed in the public header. -
Whether the Dashboard needs a profile selector. - How Player and Coach
portfolio entries are grouped. - Whether a visitor can browse each
associated role profile. - How profile editing selects the target role
profile.

Audit the existing primary-profile rules and user-facing selection
flows. If no suitable rule exists, propose one explicitly for approval
rather than silently selecting the first database record. A public
Account remains the single identity, but the page must not discard or
merge distinct role-profile data incorrectly.

------------------------------------------------------------------------

## 6. Implementation phases

Each phase should include repository inspection, implementation,
automated tests, and a short report of changed files, design decisions,
and remaining risks. The agent should not proceed to a later phase if a
blocking architectural or privacy issue remains unresolved.

### Phase 0 --- Repository audit and technical proposal

**Goal:** Understand what already exists and adapt this plan before
implementation.

Tasks: 1. Inspect both repositories and report the current branch/status
without overwriting local changes. 2. Map Account, PlayerProfile,
CoachProfile, and their associations, including multiple profiles per
Account. 3. Inspect Account slug behaviour and existing public routes.
4. Inspect PlayerDetail, CoachDetail, AccountDetail, directories, and
account settings pages. 5. Audit tournaments, participation/results,
teams, temporary partnerships, organisations, training sessions,
assessments, skill-level calculations, coach relationships,
achievements, qualifications, and media. 6. Audit Friends/Followers,
block, silence, and visibility-related code. 7. Inspect authentication
and anonymous API access patterns. 8. Inspect serializers,
policies/authorisation, controllers, services, query objects,
pagination, caching, and API tests. 9. Inspect ActiveStorage and any
existing Cloudflare R2 or video provider integration. 10. Identify
reusable frontend components, responsive tabs, gallery components,
forms, and API hooks. 11. Identify duplicated concepts or inconsistent
naming in this plan versus the repositories. 12. Propose a revised
architecture and phase breakdown.

**Deliverables:** - Existing-model and route map. -
Reuse-versus-new-build matrix. - Privacy/security risk list. -
Recommended API contract. - Recommended frontend page/component
structure. - List of deviations from this proposal and reasons.

**Acceptance criteria:** - No feature code is written before the audit
report is reviewed. - The report explicitly addresses multiple
PlayerProfiles/CoachProfiles per Account. - The report identifies
existing records that must be reused. - The report identifies what can
be delivered without migrations.

**AI coding prompt:**

> Audit the BeachVolleyballHub API and frontend repositories for the
> Public Profiles & Sports Portfolios feature. Treat the supplied plan
> as a proposal, not a specification. Do not implement anything yet.
> Inspect the actual models, migrations, associations, routes,
> controllers, serializers, policies, services, tests, frontend
> routes/pages/components, API client, social connections, media
> handling, and slug behaviour. Map the existing Account, PlayerProfile,
> and CoachProfile relationships, remembering that an Account may have
> multiple profiles of either role. Identify existing functionality that
> should be reused, duplicated concepts, naming inconsistencies, missing
> requirements, privacy risks, and simpler alternatives. Return a
> concrete architecture and phased implementation recommendation, with
> file references and reasons for every proposed new model or endpoint.
> Explicitly state where you recommend changing this plan. Do not assume
> proposed filenames or API routes are correct.

### Phase 1 --- Public Account identity and Profile tab

**Goal:** Establish the canonical public Account page and Profile-first
tab experience.

Tasks: 1. Confirm canonical Account slug and route. 2. Implement the
public Account read endpoint or extend the appropriate existing
endpoint. 3. Build the public profile page shell. 4. Build the profile
header with public photo, optional cover, display name, username, bio,
public location, and applicable role indicators. 5. Implement the tab
navigation with Profile as the default tab. 6. Render tabs conditionally
where the Account has PlayerProfile(s) and/or CoachProfile(s). 7. Handle
missing optional data and accounts with only one role or neither role.
8. Add public navigation links from appropriate existing user-name/photo
surfaces. 9. Ensure the page works for anonymous visitors. 10. Preserve
existing administrative and catalogue pages.

**Acceptance criteria:** - One canonical public URL per Account. -
Profile is the first/default tab. - Tabs remain within the same public
Account page. - The page supports multiple role profiles without
silently dropping information. - No private fields are returned by the
API. - Existing detail/admin flows continue to work. - Responsive
desktop and mobile behaviour is tested.

**AI coding prompt:**

> Implement Phase 1 using the architecture approved after the repository
> audit. Build the canonical public Account page with the Profile tab as
> the default first view and an in-page tab system for the remaining
> sections. Use the Account slug, not a PlayerProfile or CoachProfile
> identifier, for the public identity URL. Support Accounts with
> multiple PlayerProfiles and/or CoachProfiles according to the audited
> selection/presentation rules. Reuse existing components, API patterns,
> and styling. Do not implement portfolio CRUD or broad privacy settings
> yet, but do not expose private fields. Preserve existing PlayerDetail,
> CoachDetail, AccountDetail, and admin workflows. Add backend and
> frontend tests for anonymous access, slug resolution, role
> combinations, missing data, and responsive/tab behaviour. Report all
> changed files and any deviations from the approved architecture.

### Phase 2 --- Privacy and visibility foundation

**Goal:** Implement secure, consistent visibility before exposing
detailed portfolio data.

Tasks: 1. Implement or reuse Public/Friends/Private visibility rules. 2.
Resolve viewer identity, including anonymous visitors. 3. Reuse existing
friendship and block relationships. 4. Ensure Follow does not grant
Friends visibility. 5. Ensure blocked accounts cannot access restricted
content. 6. Implement visibility at the appropriate field, section,
entry, and media levels. 7. Build owner privacy settings UI. 8. Filter
data in queries/policies/serializers before returning it. 9. Review
counts, dashboard aggregates, pagination, search, nested associations,
and media URLs for leaks. 10. Define safe caching behaviour for public
and personalised responses.

**Acceptance criteria:** - Public content is visible to logged-out
visitors. - Friends content is visible only to accepted friends. -
Private content is visible only to the owner. - Followers do not gain
Friends access. - Blocked users cannot bypass restrictions. - Private
records and metadata are absent from API responses. - Hidden records do
not affect public counts or aggregates. - Automated tests cover owner,
anonymous visitor, unrelated logged-in visitor, friend, follower, and
blocked visitor.

**AI coding prompt:**

> Implement Phase 2 using the repository's existing authorisation and
> social-connection patterns. Establish Public, Friends, and Private
> visibility. The Rails API must enforce access before serialisation;
> never rely on React to hide private fields or records. Reuse
> accepted-friend and block relationships. Following must not grant
> Friends access; silence must affect notifications only. Check indirect
> leaks through counts, aggregates, pagination, nested associations,
> search, cached responses, and media URLs. Build the owner privacy
> controls using existing settings/form patterns. Add comprehensive
> request, policy, service, and frontend tests for anonymous, owner,
> unrelated user, accepted friend, follower-only, and blocked viewers.
> If the proposed visibility model duplicates an existing mechanism,
> adapt the implementation and explain why.

### Phase 3 --- Player portfolio and manual history

**Goal:** Present player sporting history while reusing official BVBH
records.

Tasks: 1. Add or adapt player portfolio sections. 2. Support manual
historical tournament participation/results. 3. Support permanent teams
and temporary tournament partnerships. 4. Support current/previous
organisation affiliations. 5. Support player achievements. 6. Support
manual historical training entries. 7. Integrate official training
history from existing training-session participation records. 8. Support
upcoming competitions/planned participation. 9. Associate entries with
the correct PlayerProfile where necessary, while respecting multiple
profiles per Account. 10. Add ownership validation and CRUD for
owner-managed entries. 11. Add source/provenance and
self-reported/not-official labels. 12. Apply visibility to every entry.
13. Present official and self-reported entries together where useful
without conflating them.

**Acceptance criteria:** - Manual historical records can be added,
edited, and removed by their owner. - Official training/tournament data
is reused rather than copied. - Temporary tournament partnerships are
not represented as permanent teams. - Self-reported records are clearly
labelled. - Entries cannot be attached to another user's profile without
authorisation. - Visibility tests cover every record category. - Empty
and partially completed portfolios render cleanly.

**AI coding prompt:**

> Implement Phase 3, the Player portfolio, based on the audited domain
> model. First verify which tournament, participation/result, team,
> partnership, organisation, achievement, training, and upcoming-event
> models already exist. Reuse official records and avoid duplicating
> them. Add only the minimum manual-history structures required. Support
> permanent teams and temporary tournament partnerships as distinct
> concepts. Support historical training entries alongside official
> training sessions, using existing participant relationships for
> official activity. Handle Accounts with multiple PlayerProfiles
> according to the approved rules. Every manual record must be visibly
> marked Self-reported --- Not official, and each entry must obey the
> visibility policy. Implement owner CRUD, validation, API
> serialisation, UI sections, and tests. Do not implement official
> record creation, approval, or external linking workflows.

### Phase 4 --- Coach portfolio and manual history

**Goal:** Present coaching experience and credentials without
duplicating existing coaching relationships.

Tasks: 1. Add or adapt coaching experience history. 2. Support current
and previous organisations. 3. Show teams coached using existing
relationships where possible. 4. Show players coached only where
disclosure is authorised. 5. Integrate official training sessions
conducted. 6. Support manual historical coaching activities. 7. Support
qualifications/certifications. 8. Support coaching achievements. 9.
Support multiple CoachProfiles per Account. 10. Apply source labels,
ownership, validation, and visibility.

**Acceptance criteria:** - Official coaching relationships and sessions
are reused. - Manual history is clearly marked as self-reported/not
official. - Private player information is not exposed through coach
pages. - Multiple CoachProfiles are represented according to approved
rules. - All CRUD and visibility paths are covered by tests.

**AI coding prompt:**

> Implement Phase 4, the Coach portfolio. Audit and reuse existing
> coach, organisation, team, player relationship, and training-session
> models. Add only the minimum structures for historical experience,
> qualifications, and achievements that are not already represented.
> Support multiple CoachProfiles per Account. Do not expose a player's
> information unless that player and the relevant relationship permit
> it. Clearly distinguish self-reported history from official BVBH
> records. Apply the shared privacy rules to every item. Build owner
> management forms and public read views, with tests for ownership,
> multiple coach profiles, player privacy, and official-versus-manual
> provenance.

### Phase 5 --- Sports Dashboard and statistics

**Goal:** Aggregate the visible player and coach information into a
useful overview.

Tasks: 1. Implement a dashboard query/service/presenter using existing
data. 2. Build player and coach views or a role selector where needed.
3. Display relevant visible skill level and its existing source. 4.
Aggregate tournament, training, team, organisation, achievement, and
coaching data. 5. Distinguish official and self-reported records where
useful. 6. Provide activity-over-time views only where data quality
supports them. 7. Ensure all counts and charts use the same visibility
scope as the underlying lists. 8. Add sensible empty states and avoid
implying missing data means no experience.

**Acceptance criteria:** - Dashboard does not own duplicate domain
data. - Statistics reconcile with visible records. - Hidden records do
not affect totals, charts, or labels. - Skill level uses the existing
calculation/source of truth. - Accounts with both roles can explore both
perspectives. - Dashboard performance is acceptable and query counts are
tested/monitored.

**AI coding prompt:**

> Implement Phase 5, the Sports Dashboard. Build it as a read-only
> aggregation over existing official records and approved portfolio
> entries. Do not create duplicate statistics or a second skill-level
> calculation. Respect visibility before aggregating; a hidden record
> must not influence public totals, charts, date ranges, or wording.
> Support player and coach perspectives for Accounts with both roles,
> following the approved multiple-profile approach. Where meaningful,
> distinguish official from self-reported data. Add tests that compare
> dashboard values with the visitor-visible underlying records,
> including friend, follower-only, blocked, anonymous, and owner
> scenarios. Review query performance and avoid N+1 queries.

### Phase 6 --- Photos and videos

**Goal:** Add public media galleries and owner media management.

Tasks: 1. Audit current ActiveStorage, R2 plans/integration, and video
handling. 2. Reuse the current media storage and attachment patterns. 3.
Implement Photos and Videos tabs. 4. Support metadata, categories,
descriptions, dates, and featured media as appropriate. 5. Apply
visibility to each media item. 6. Secure original files, variants,
thumbnails, and video references. 7. Add owner upload, edit, reorder,
and delete flows where supported by current infrastructure. 8. Add
moderation/validation rules consistent with the existing application. 9.
Ensure gallery pagination/lazy loading and responsive layouts.

**Acceptance criteria:** - No duplicate storage system is introduced
without a documented reason. - Private media cannot be fetched by
unauthorised users. - Visibility applies to thumbnails, variants, and
original assets. - Media metadata does not leak hidden content. - Upload
limits, content types, and error handling are tested. - Gallery
performance and mobile usability are acceptable.

**AI coding prompt:**

> Implement Phase 6, Photos and Videos. Begin by auditing the existing
> ActiveStorage setup, current Cloudflare R2 integration/plans, and any
> video provider conventions. Reuse the existing media architecture; do
> not introduce a second storage system without explaining why it is
> necessary. Build the public galleries and owner management flows with
> metadata and per-item visibility. Secure originals, variants,
> thumbnails, and external video references consistently. Add tests for
> authorised and unauthorised access to media files and metadata, plus
> upload validation, pagination, and responsive UI. Do not assume all
> video content should be uploaded to ActiveStorage.

### Phase 7 --- Social integration and profile discovery

**Goal:** Connect public profiles to the existing social graph and
discovery surfaces.

Tasks: 1. Add Friend and Follow actions to the public profile header
using existing endpoints and state transitions. 2. Display social counts
only if allowed and accurate. 3. Ensure block and silence behaviour
remains consistent. 4. Link public Account identities from appropriate
player/coach directories and public lists. 5. Add Share action using the
canonical Account URL. 6. Consider QR code support only if it fits
existing product patterns and is in scope. 7. Preserve existing
directory filters and admin tools.

**Acceptance criteria:** - No duplicate friend/follow implementation. -
Existing request, accept, decline, retry-after-30-days, silence, and
block rules remain intact. - Follow does not change content
permissions. - Public links resolve to the canonical Account page. -
Blocked relationships are handled safely in both directions according to
existing rules.

**AI coding prompt:**

> Implement Phase 7 by integrating the public Account page with the
> existing Friends/Followers feature. Reuse its API, state machine, and
> UI patterns; do not create a second social system. Preserve the
> established rules: a declined friend request can be sent again after
> 30 days, silence suppresses notifications only, and an Account cannot
> remove a follower except through the existing silence or block
> options. Following does not grant Friends-only profile access. Add
> Friend, Follow, and Share actions where appropriate, and connect
> names/photos in suitable directories and public participant lists to
> the canonical Account slug. Test all relevant social states and
> blocked-user behaviour.

### Phase 8 --- SEO, accessibility, performance, and security hardening

**Goal:** Prepare public profiles for reliable production use.

Tasks: 1. Add appropriate page titles, descriptions, canonical URLs, and
social preview metadata. 2. Ensure public-only content is used in
metadata and previews. 3. Review anonymous access, rate limiting, abuse
protection, and enumeration risks. 4. Review slug handling and account
discovery privacy. 5. Audit caching and CDN behaviour for
personalised/private responses. 6. Review database indexes and query
plans. 7. Add pagination and limits to histories and galleries. 8. Check
keyboard navigation, focus management, accessible tab semantics, labels,
and contrast. 9. Test responsive layouts and image loading. 10. Review
logging to ensure private profile content is not unnecessarily logged.
11. Run full backend/frontend suites and security checks.

**Acceptance criteria:** - Public metadata contains no private
information. - No privacy bypass through cached pages, CDN, media, API,
or social previews. - No significant N+1 or unbounded history/media
queries. - Tabs and controls are keyboard accessible. - Automated test
suites pass and known limitations are documented.

**AI coding prompt:**

> Complete Phase 8 hardening for Public Profiles & Sports Portfolios.
> Review SEO metadata, canonical URLs, social previews, rate limiting,
> slug enumeration, cache/CDN behaviour, media access, query
> performance, indexes, pagination, accessibility, responsive layouts,
> and logging. Metadata and previews must contain only information
> permitted for anonymous visitors. Verify that Friends-only and Private
> content cannot leak through caches, media variants, counts, nested
> endpoints, or social preview tags. Run all relevant backend and
> frontend tests, add missing regression tests, and provide a concise
> production-readiness report with unresolved risks.

### Phase 9 --- End-to-end validation and release

**Goal:** Verify the feature as a complete product experience and
release safely.

Tasks: 1. Create test accounts for all role combinations: - Account with
no PlayerProfile/CoachProfile. - Account with one PlayerProfile. -
Account with multiple PlayerProfiles. - Account with one CoachProfile. -
Account with multiple CoachProfiles. - Account with both player and
coach profiles. 2. Test visitors: - Logged out. - Logged-in unrelated
user. - Follower only. - Accepted friend. - Blocked account. - Owner. 3.
Test all visibility levels across profile fields, portfolios,
dashboards, photos, and videos. 4. Test manual and official records
together. 5. Test mobile and desktop. 6. Check migration safety,
deployment order, and rollback. 7. Verify production configuration and
storage/CDN behaviour. 8. Release incrementally and monitor
errors/performance.

**Acceptance criteria:** - All role and viewer combinations behave as
expected. - No private data is exposed. - Official records are not
duplicated. - Existing BVBH workflows remain functional. - Deployment
and rollback steps are documented.

**AI coding prompt:**

> Perform end-to-end validation of Public Profiles & Sports Portfolios
> against the approved requirements and implementation decisions.
> Exercise all Account role combinations, including multiple
> PlayerProfiles and CoachProfiles, and all viewer types: anonymous,
> unrelated logged-in user, follower-only, accepted friend, blocked
> account, and owner. Verify Public/Friends/Private visibility across
> every tab, API endpoint, dashboard aggregate, gallery, thumbnail, and
> shared preview. Check official versus self-reported records, canonical
> slugs, existing admin/detail workflows, mobile/desktop accessibility,
> migrations, deployment, and rollback. Fix confirmed defects, add
> regression tests, and produce a release checklist. Do not broaden
> scope with deferred features.

------------------------------------------------------------------------

## 7. Explicitly deferred functionality

The following are **not part of this implementation**:

1.  Allowing Accounts to create or propose official tournaments.
2.  Allowing Accounts to create or propose official organisations.
3.  Allowing Accounts to create or propose official training activities.
4.  Approval workflows for user-created official records.
5.  Linking manually entered external records to official BVBH records.
6.  Organisation owner/admin workflows for linking external records.
7.  Advanced verification of self-reported history.

These may be future features. The data model should not make them
unnecessarily difficult, but do not build speculative abstractions or
workflows now. Manual history remains self-reported and clearly
labelled.

------------------------------------------------------------------------

## 8. Testing strategy

Testing must be designed around privacy and data provenance, not just
successful rendering.

### Backend

-   Model validations and ownership.
-   Policies/visibility resolver.
-   Request specs for anonymous and authenticated visitors.
-   Serialization excludes inaccessible attributes and associations.
-   Dashboard aggregates respect viewer visibility.
-   Media file/variant access respects visibility.
-   Multiple PlayerProfiles and CoachProfiles.
-   Official records are reused, not duplicated.
-   Query performance and N+1 checks where supported.

### Frontend

-   Profile-first default tab.
-   Correct conditional tabs.
-   Multiple role-profile selection/presentation.
-   Loading, empty, error, and partial-data states.
-   Owner-only editing controls.
-   Visibility controls and preview.
-   Self-reported labels.
-   Social action states.
-   Responsive and keyboard-accessible tabs.
-   Gallery pagination/lazy loading.

### Security regression matrix

  -----------------------------------------------------------------------
  Viewer                     Public            Friends            Private
  -------------- ------------------ ------------------ ------------------
  Anonymous                     Yes                 No                 No
  visitor                                              

  Unrelated                     Yes                 No                 No
  logged-in                                            
  account                                              

  Follower only                 Yes                 No                 No

  Accepted                      Yes                Yes                 No
  friend                                               

  Blocked         Only as permitted          No bypass                 No
  account        by the established                    
                      block policy;                    
                  verify explicitly                    

  Owner                         Yes                Yes                Yes
  -----------------------------------------------------------------------

The exact behaviour for public content when a block exists should follow
the existing block policy. The key requirement is that blocking must not
provide a route around restrictions.

------------------------------------------------------------------------

## 9. Data provenance and presentation rules

Every portfolio item should have a clear origin:

-   **Official BVBH record:** backed by an existing platform record and
    relationship.
-   **Self-reported:** manually entered by the Account owner; not
    verified by BVBH.

Do not label a record "verified" merely because it is stored in BVBH. Do
not make manual records appear official through visual styling or
aggregation. When combining records in a timeline or dashboard, preserve
source distinctions.

If a future workflow links an external history entry to an official
record, that should be a separate, explicitly approved feature with its
own audit trail and validation rules.

------------------------------------------------------------------------

## 10. UX and visual design principles

-   Follow the current BeachVolleyballHub visual identity and component
    system.
-   Keep the design consistent with the rest of the application.
-   Use the existing minimalist black/white direction; do not introduce
    a separate visual language for public profiles.
-   Make Profile the first/default tab.
-   Keep all public tabs within one Account page.
-   Use clear role indicators for Player and Coach.
-   Use a visible but restrained "Self-reported --- Not official"
    marker.
-   Provide useful empty states without suggesting that the person has
    no experience.
-   Ensure mobile tabs are easy to discover and operate.
-   Avoid exposing private information in profile previews, cards,
    metadata, or share snippets.

------------------------------------------------------------------------

## 11. Definition of done

The feature is complete when:

-   Every Account has a canonical public profile URL based on its
    Account slug.
-   The public page opens on the Profile tab and uses in-page tabs.
-   Player and Coach tabs appear when relevant and support multiple role
    profiles.
-   The portfolio supports manual historical entries and integrates
    existing official training and other relevant records.
-   Temporary tournament partnerships and permanent teams are
    represented appropriately.
-   Self-reported information is clearly distinguished from official
    BVBH data.
-   Photos and videos use the existing media architecture and enforce
    visibility.
-   Public/Friends/Private visibility is enforced by the API.
-   Dashboard statistics reflect only data visible to the current
    visitor.
-   Friends/Followers actions reuse the existing social feature.
-   Existing admin, catalogue, training, tournament, and account
    workflows continue to work.
-   Tests cover role combinations, privacy states, provenance, media,
    and responsive UI.
-   Deferred functionality remains out of scope.

------------------------------------------------------------------------

## 12. Instructions to the AI coding agent

Before every phase: 1. Re-read the relevant section of this plan. 2.
Inspect the current code rather than relying on assumptions from an
earlier phase. 3. Check whether another phase or existing feature has
already implemented the required capability. 4. Identify the smallest
safe implementation. 5. State any conflicts, duplications, or proposed
changes to this plan before proceeding when they materially affect
architecture, data, privacy, or user experience.

During implementation: - Follow existing repository conventions. - Do
not overwrite unrelated user changes. - Do not perform broad refactors
unless necessary and approved. - Do not add dependencies without
explaining the need. - Do not create speculative models or generic
frameworks. - Add migrations only when the audited design requires
them. - Add tests with each meaningful change. - Keep API and frontend
contracts aligned. - Keep privacy enforcement server-side. - Document
non-obvious decisions.

After every phase, report: - What was implemented. - Files changed. -
Migrations and routes added/changed. - Tests run and results. - Existing
functionality reused. - Deviations from this proposal and why. - Risks,
follow-up work, and any decisions requiring the product owner's input.

**Final reminder:** This document is a product and implementation
proposal. The AI coding agent is expected to use engineering judgement,
inspect the actual repositories, discover inconsistencies and
duplications, and recommend or make justified architectural adjustments.
The goal is a coherent, secure, maintainable BeachVolleyballHub
feature---not literal compliance with every suggested filename, model,
endpoint, or phase detail.
