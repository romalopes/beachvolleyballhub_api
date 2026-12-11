# BeachVolleyballHub — Homepage People & Connections
## Repository-audited implementation plan
**Prepared:** 13 December 2026  This plan has been superseded by the new `beachvolleyballhub_people_connections_implementation_plan.md` at the repository root (in `beachvolleyballhub_api/docs/`), which contains the full implementation plan with code consistency analysis and all 10 phases.

**Repositories:**
- Frontend: `romalopes/beachvolleyballhub_frontend` — React, Vite, TypeScript, React Router, Vitest
- API: `romalopes/beachvolleyballhub_api` — Rails API, Pundit, Minitest

**Prepared:** 10 December 2026  
**Repositories:**
- Frontend: `romalopes/beachvolleyballhub_frontend` — React, Vite, TypeScript, React Router, Vitest
- API: `romalopes/beachvolleyballhub_api` — Rails API, Pundit, Minitest

**Feature objective:** Improve the homepage (`/`) with a compact People & Connections experience containing:
1. My Friends
2. People You May Know (friends of friends)
3. Find People (member search and public-profile navigation)

**Status:** This is a proposed, repository-informed implementation plan. It is not an instruction to implement every proposed file or endpoint exactly as written. The implementation agent must inspect the current branch and complete repositories before changing code, identify newer changes, inconsistencies, duplication and better existing abstractions, then adapt the plan.

---

# 1. Executive recommendation

Build on the existing IDENTITY-277 Friends & Followers implementation and IDENTITY-281 Public Profiles implementation. Do not rebuild social relationships, public profiles, social actions, notifications, or existing management pages.

The new work is primarily:
- A homepage composition that reuses existing social capabilities.
- A dedicated People discovery page and API search endpoint.
- A friends-of-friends recommendation query/service and API endpoint.
- Shared account-card/list presentation where the current code has duplicated markup.
- Fixes to confirmed incomplete or inefficient existing social UI behaviour.

The central identity is **Account**, not PlayerProfile or CoachProfile. One Account may own both a player profile and a coach profile. Discovery must return one result per Account and may show both role labels on the same card.

## 1.1 Proposed user experience

Homepage `/`:
- **My Friends:** small preview, suggested maximum 8.
- **People You May Know:** small preview, suggested maximum 5.
- **Find People:** a compact search input and a link to full discovery.
- **Friend requests:** optionally surface a small pending-request preview or count using existing request data/badge. Do not create a second request system.

Dedicated pages:
- `/friends`: existing complete friends management page.
- `/friend-requests`: existing received/sent request management page.
- `/followers`, `/following`, `/blocked`: existing management pages.
- `/people`: proposed new people discovery/search page.
- `/profiles/:slug`: existing public profile destination.

The home page is already a substantial dashboard with weather, locations, places to play, agenda and volleyball resources. The social section should be compact, responsive and positioned after the most important existing dashboard content unless the current layout audit suggests a better location. Do not turn the homepage into a social news feed or displace the weather/training/tournament experience.

## 1.2 Product principles

- Friendship is a mutual accepted relationship.
- Following is a separate one-way relationship.
- A follower is not automatically a friend.
- A friend is not automatically followed.
- Friend requests require acceptance.
- A decline has the existing 30-day cooldown; cancellation does not.
- Blocking has the existing mutual social-graph cleanup behaviour.
- Silencing affects notifications only; it does not remove a follower.
- Unblocking does not restore relationships removed during blocking.
- Social relationships do not grant access to private profile sections.
- Do not expose unclaimed/staff-created roster accounts as public members.
- Do not expose private locations, contact details or private profile fields in search/recommendations.
- Do not duplicate an Account because it has both player and coach profiles.

---

# 2. Repository audit findings

The following findings were confirmed by reading the repositories and their current `main` branch files during this review. The implementation agent must re-check them before coding because the repositories may change.

## 2.1 Existing API social architecture

The API contains the IDENTITY-277 social graph:

| Area | Existing implementation | Reuse requirement |
|---|---|---|
| Friendship | `app/models/friendship.rb` | Reuse; do not create another friendship table/model |
| Friendship policy | `app/policies/friendship_policy.rb` | Reuse policy conventions and account scoping |
| Friendship controller | `app/controllers/api/v1/friendships_controller.rb` | Reuse existing accepted-friend list |
| Friendship payload | `app/controllers/concerns/friendship_payloads.rb` | Review and extend account summary only if justified |
| Follows | `app/models/account_follow.rb` | Reuse |
| Blocks | `app/models/account_block.rb` | Reuse |
| Graph helpers | `app/models/concerns/social_graph.rb` | Reuse existing predicates |
| Relationship state | `app/controllers/api/v1/relationships_controller.rb` | Reuse for viewer-specific relationship state |
| Notifications | `Notifications::Publisher`, `WorkflowEvents` | Reuse existing notification events |
| Request management | `FriendshipRequestsController` and `FriendshipsController` | Reuse existing lifecycle |

Existing routes include:
- `POST /api/v1/friendships`
- `GET /api/v1/friendships`
- `GET /api/v1/friendship_requests/received`
- `GET /api/v1/friendship_requests/sent`
- `GET /api/v1/friendship_requests/count`
- `POST /api/v1/friendships/:id/accept`
- `POST /api/v1/friendships/:id/decline`
- `POST /api/v1/friendships/:id/cancel`
- `DELETE /api/v1/friendships/:id`
- `POST /api/v1/account/follows`
- `GET /api/v1/account/follows/followers`
- `GET /api/v1/account/follows/following`
- `POST /api/v1/account/follows/:id/silence`
- `POST /api/v1/account/follows/:id/unsilence`
- `POST /api/v1/account/blocks`
- `GET /api/v1/account/blocks`
- `DELETE /api/v1/account/blocks/:id`
- `GET /api/v1/accounts/:account_id/relationship`

The API implementation documentation is in:
`docs/IDENTITY_277_Friends & Followers Implementation Plan/`

Its README reports:
- 146 API tests and 344 assertions for the documented social implementation.
- 29 frontend social tests.
- Frontend build passing.
- 34 pre-existing frontend test failures in unrelated areas at the time of that documentation.
These are historical reported results, not fresh test results from this audit.

### Friendship model details

`Friendship` stores request history and statuses:
`pending`, `accepted`, `declined`, `cancelled`, `ended`.

It uses a canonical unordered account pair and a partial unique index to prevent two active relationships between the same accounts in opposite directions. Preserve this invariant.

`FriendshipPolicy::Scope` resolves accepted friendships involving the current account. Use this scope or the equivalent existing service/policy pattern; do not query all friendships and filter them in React.

### Existing friend list implementation

`app/controllers/api/v1/friendships_controller.rb#index` returns the current account's accepted friendships with pagination and `FriendshipPayloads`.

The payload's account summary currently includes:
- account ID
- account slug
- display name (AccountProfile display name, falling back to account full name)
- avatar URL

It does not currently provide a complete discovery card DTO with public role labels and visible location. Do not assume it does.

## 2.2 Existing public-profile architecture

Relevant API files:
- `app/models/account_profile.rb`
- `app/controllers/api/v1/public_profiles_controller.rb`
- `app/controllers/api/v1/relationships_controller.rb`
- `app/policies/account_profile_policy.rb` (confirm exact current policy during implementation)
- `app/models/concerns/sluggable.rb`

Existing public profile routes include:
- `GET /api/v1/profiles/:slug`
- `GET /api/v1/profiles/:slug/dashboard`
- `GET /api/v1/profiles/:slug/player`
- `GET /api/v1/profiles/:slug/coach`
- `GET /api/v1/profiles/:slug/photos`
- `GET /api/v1/profiles/:slug/videos`
- `GET /api/v1/profiles/:slug/about`

The React route is already:
`/profiles/:slug`

Use this existing route. Do not introduce a second public profile page or route family.

`PublicProfilesController#set_account` resolves by `Account.slug`, with numeric account ID fallback. The frontend's current social links use `account.slug || account.id`. Preserve this contract unless a current audit identifies a deliberate migration.

### Visibility is a critical constraint

`AccountProfile` currently supports only:
- `public`
- `private`

Its section visibility also supports only `public` and `private`. The model explicitly states that there is no friends visibility level in this version.

`AccountProfile#as_public_json` serializes public profile information, role profiles and public locations only. Private fields and contact details are not part of the public DTO.

`AccountLocation` has a `friends` visibility value in its data model, but `AccountProfile#public_locations` currently selects only explicitly public locations. The `friends` option is not enabled for this public profile feature.

**Do not change these privacy rules as part of People & Connections.** If a future product decision introduces friends-visible profile fields or locations, that must be a separate, explicit design and security task.

Public profile reads have cache behaviour that distinguishes anonymous public requests from authenticated/viewer-specific requests. Keep viewer-specific relationship data out of shared public cache responses. The existing relationship endpoint is `private, no-store`; reuse that separation.

## 2.3 Existing API account search is not a public member directory

`config/routes.rb` defines a collection search route for accounts.

`app/controllers/api/v1/accounts_controller.rb#search`:
- Requires authentication.
- Explicitly restricts access to `Current.user.content_manager?`.
- Searches `Account.joins(:contact_detail)`.
- Includes recorded accounts that may not yet be claimed by a login User.
- Returns staff/roster-oriented account data.

This is not suitable for public People discovery. Do not simply remove its authorization or reuse it for the new page.

Create a separate, explicitly scoped member-discovery endpoint that returns only eligible member Accounts and only fields safe for discovery.

The implementation agent must audit all existing account/player/coach search endpoints before deciding whether a safe reusable query object already exists.

## 2.4 Existing frontend social implementation

Relevant files confirmed in the frontend:
- `src/api.ts`
- `src/App.tsx`
- `src/components/nav-config.ts`
- `src/pages/Home.tsx`
- `src/pages/Friends.tsx`
- `src/pages/FriendRequests.tsx`
- `src/pages/Followers.tsx`
- `src/pages/Following.tsx`
- `src/pages/BlockedAccounts.tsx`
- `src/components/profile/PublicProfileHeader.tsx`
- `src/components/profile/SocialActions.tsx`
- `src/components/social/SocialSkeleton.tsx`
- `src/components/FriendRequestBadge.tsx`

Existing routes in `App.tsx`:
- `/friends`
- `/friend-requests`
- `/followers`
- `/following`
- `/blocked`
- `/profiles/:slug`
- `/`

All social management routes are wrapped in `AuthenticatedRoute`. Preserve this behaviour.

`nav-config.ts` already has a Social sidebar group containing Friends, Friend Requests, Followers, Following and Blocked. Add People/Discover only if the audit confirms this is the desired navigation location; do not duplicate or rename the existing social routes.

`Home.tsx` already handles:
- Disciplines, skills and drills.
- Location detection and location search.
- Weather.
- Places to play.
- Upcoming agenda and event filtering.
- Existing dashboard navigation/resource sections.

Integrate social content into this existing page without rewriting or duplicating its current loading, location, weather or agenda logic.

### Existing social API client methods

`src/api.ts` already has methods for:
- `createFriendshipRequest`
- `getFriendships`
- `getReceivedFriendRequests`
- `getSentFriendRequests`
- `getPendingFriendRequestCount`
- `acceptFriendshipRequest`
- `declineFriendshipRequest`
- `cancelFriendshipRequest`
- `endFriendship`
- `followAccount`
- `getFollowers`
- `getFollowing`
- `unfollowAccount`
- `silenceFollower`
- `unsilenceFollower`
- `blockAccount`
- `getBlockedAccounts`
- `unblockAccount`
- `getRelationship`
- `publicProfile`

Reuse these methods. Add only the API methods and types required for genuinely new discovery/recommendation endpoints.

## 2.5 Confirmed frontend inconsistencies and defects to review

### A. Friends page contains an incomplete Unfriend action

`src/pages/Friends.tsx` displays an Unfriend button, but the click handler contains a TODO and does not call the existing `api.endFriendship`.

Fix this as part of the social integration phase. Keep confirmation/undo expectations consistent with current product conventions. Handle loading, API errors and list refresh/state removal.

### B. Friends search is only current-page filtering

`Friends.tsx` fetches 20 records and filters the fetched array in React. This means the search cannot find a friend on another page.

The same pattern appears in `Followers.tsx`. The implementation agent must inspect Following and Blocked pages too.

For the new People discovery feature, use server-side search with pagination. For existing social management pages, decide whether server-side filtering is appropriate and implement it only where the API supports it or a narrowly scoped extension is justified. Do not present local page filtering as complete directory search.

### C. Friend Requests page has duplicate fetch effects

`FriendRequests.tsx` has two `useEffect` hooks triggered by `tab`:
- One fetches requests and updates the URL search parameter.
- Another fetches page 1 and resets the page.

This can issue duplicate requests on tab changes and makes request/page state harder to reason about.

Consolidate the fetch lifecycle into one predictable effect/callback. Preserve the URL tab behaviour and pagination.

### D. Repeated social list UI

The social pages repeat patterns for:
- Loading/error states.
- Search input and clear action.
- Pagination controls.
- Account avatar/name links.
- Empty states.
- Action buttons and refresh behaviour.

Do not perform a large UI rewrite just to remove repetition. First identify which repeated patterns are genuinely shared and create small reusable components/hooks where they improve consistency without introducing excessive abstraction.

Possible candidates (names are suggestions, not mandatory):
- `AccountProfileCard` / `SocialAccountCard`
- `SocialSearchInput`
- `SocialPagination`
- `usePaginatedSocialList`
- `SocialEmptyState`

Avoid a generic component with many conditionals for every social page. Keep domain-specific actions in the relevant page or feature component.

### E. Profile card DTO mismatch

The API `FriendshipPayloads#account_summary` returns a minimal summary. Public profile pages use `AccountProfile` data. The frontend has `AccountSummary`, `PublicProfileData` and `RelationshipState` types.

Review whether a single small account-card DTO can safely serve:
- Friends list preview.
- Friend list page.
- People search.
- Friends-of-friends suggestions.

Do not force the full public profile response into list endpoints. Keep payloads compact. A card DTO should contain only fields needed by the card, and should never include private contact data or unapproved location details.

### F. Social tests need a baseline, not assumptions

The IDENTITY-277 README reports 29 frontend social tests and 34 unrelated pre-existing failures at that time. Re-run the current suite before modifying tests. Distinguish:
- Existing baseline failures.
- Failures introduced by this work.
- Flaky/environmental failures.

Do not claim all tests pass unless the full current test command confirms it.

---

# 3. Scope and non-goals

## 3.1 In scope

- Homepage social preview.
- My Friends preview.
- Friends-of-friends recommendations.
- Member search/discovery.
- Public profile navigation.
- Account-level role labels (Player, Coach, or both).
- Safe display of public avatar/name/location only where the current public DTO permits it.
- Existing friendship action integration.
- Reuse of existing social pages and notifications.
- Performance, privacy and regression tests.

## 3.2 Out of scope for this implementation

- New friendship/follow/block models.
- A new messaging/chat system.
- A social feed or posts.
- AI-powered recommendations.
- External Facebook/Instagram contact import.
- Automatic friend creation based on tournament participation.
- Automatic following when a friendship is accepted.
- New profile visibility levels.
- Granting friends access to private sections or private locations.
- Rebuilding public profile pages.
- Replacing existing social navigation.
- Rewriting the entire homepage.

## 3.3 Suggested MVP limits

Homepage:
- Up to 8 friends.
- Up to 5 recommendations.
- Search input with a link to `/people`.

Dedicated `/people` page:
- Search by display name/name and username/slug where supported by current account identity data.
- Optional Player and Coach filters, with a person who has both roles still appearing once.
- Server-side pagination.
- View Profile action.
- Add Friend action where the relationship state permits it.

Avoid adding skill, location, organisation and tournament filters until the audit confirms the data can be queried safely and efficiently. These are potential later enhancements, not MVP requirements.

---

# 4. Proposed API design

These are proposed contracts, not pre-approved endpoint requirements. The agent must first inspect existing conventions, pagination format, error format, query objects and route organisation.

## 4.1 Friends preview

Prefer reusing the existing accepted-friend list endpoint with a small `per_page` value (for example 8). Do not create a second endpoint solely for the homepage if the existing endpoint supports the required compact result.

If the existing payload is too large or lacks a safe reusable card DTO, consider a dedicated lightweight response only after measuring the actual response and explaining why reuse is insufficient.

## 4.2 Friends-of-friends recommendations

Suggested endpoint:
`GET /api/v1/account/people/suggestions`

Suggested parameters:
- `page` or cursor, following the repository's pagination convention.
- `per_page` with a server-enforced maximum.
- Optional exclusion/dismissal state only if the product decision and persistence approach are agreed.

Suggested response:
```json
{
  "data": [
    {
      "account": {
        "id": 123,
        "slug": "sample-member",
        "display_name": "Sample Member",
        "avatar_url": null,
        "roles": ["player", "coach"]
      },
      "mutual_friends_count": 3,
      "relationship": {
        "is_following": false,
        "is_followed_by": false,
        "is_friend": false,
        "friendship_status": null,
        "pending_friendship": null,
        "can_send_friend_request": true
      }
    }
  ],
  "meta": {
    "page": 1,
    "per_page": 5,
    "total": 10,
    "total_pages": 2
  }
}
```

The final DTO should follow the existing API naming and response conventions. Do not include fields that cannot be computed correctly or safely.

### Candidate algorithm

For viewer Account `A`:
1. Find accepted friends of `A`.
2. Find accounts that are accepted friends of those friends.
3. Exclude `A`.
4. Exclude accounts already accepted friends with `A`.
5. Exclude any account with a pending friendship in either direction with `A`.
6. Exclude declined-request candidates while the existing directional 30-day cooldown prevents a request. The UI should reflect `can_send_friend_request` rather than guessing.
7. Exclude accounts blocked by `A`.
8. Exclude accounts that have blocked `A`.
9. Exclude ineligible/unclaimed/staff-only roster accounts.
10. Group by candidate Account and count distinct mutual friends.
11. Order by mutual-friend count descending, then deterministic tie-breakers (for example most recent activity only if a suitable privacy-safe signal already exists; otherwise stable account ID or creation date).
12. Paginate after deduplication and ranking.

**Important:** Do not count the same mutual friend more than once. Do not return the same candidate twice if multiple paths exist. Do not use PlayerProfile or CoachProfile IDs as the social identity.

Do not add location or shared activity weighting to the MVP algorithm. Mutual friend count is sufficient and explainable.

### Query/performance expectations

- Use SQL/ActiveRecord joins, subqueries, grouping and aggregation where practical.
- Avoid loading the entire graph into Ruby memory.
- Avoid one query per suggested account.
- Preload account profile/avatar and any safe role summary.
- Use query plans and realistic fixtures to check indexes.
- Add indexes only when justified by the actual query and current schema.
- Set a reasonable server maximum for page size.
- Use deterministic ordering to avoid unstable pagination.
- Ensure count calculation is distinct and correct.
- Do not leak private/block relationship details in the response.

### Dismiss suggestions

Do not create a new `dismissed_suggestions` table automatically.

First decide whether dismissing a suggestion is necessary for MVP. Options to evaluate:
- MVP: no persistent dismiss; the candidate naturally drops out after becoming a friend or request is sent.
- Later: persist dismissal in a dedicated account-scoped preference/interaction model if product value justifies it.

If dismiss is implemented, define expiry/reset behaviour and ensure a dismissed account is not permanently hidden unintentionally.

## 4.3 Public member search

Suggested endpoint:
`GET /api/v1/people` or `GET /api/v1/account/people/search`

Choose one route after reviewing API conventions. Do not create both.

Suggested parameters:
- `q` (minimum length and maximum length enforced server-side).
- `role` (`player`, `coach`, `all`) if supported.
- `page` / `per_page` or repository-standard cursor.

Suggested response:
```json
{
  "data": [
    {
      "id": 123,
      "slug": "sample-member",
      "display_name": "Sample Member",
      "avatar_url": null,
      "roles": ["player"],
      "public_location": null
    }
  ],
  "meta": {
    "page": 1,
    "per_page": 20,
    "total": 1,
    "total_pages": 1
  }
}
```

The actual DTO should be shared with the suggestions endpoint if their card fields are the same.

### Search eligibility and privacy

- Search only eligible registered/claimed member Accounts (confirm the exact account/user association and active-state conventions).
- Do not return staff-created unclaimed roster records.
- Do not return private email, phone, date of birth, address or contact detail.
- Do not return private location.
- Public profile visibility: decide and document whether private profiles should be excluded from public discovery. Recommended default: return only accounts whose AccountProfile is publicly visible, unless product owner explicitly chooses another behaviour.
- If an account has no AccountProfile row, do not accidentally expose fallback contact fields. Decide whether it is eligible for discovery based on current onboarding rules.
- Respect blocks in both directions. A blocked relationship should not allow search to become a bypass around the public profile's intended blocked interaction behaviour.
- Return one row per Account even when it has multiple PlayerProfiles or CoachProfiles.
- Role filters should use `EXISTS`/distinct account-level queries or equivalent, not join multiplication.
- Search should be case-insensitive and safely parameterised.
- Escape SQL wildcard characters in user input.
- Apply minimum query length and rate limiting according to existing application conventions.
- Add deterministic ordering and server-side pagination.
- Do not expose private visibility configuration or relationship history.

### Existing endpoint warning

Do not weaken the authorization on:
`GET /api/v1/accounts/search`

That endpoint is content-manager roster search and includes unclaimed accounts. Public member discovery must be a separate safe contract.

## 4.4 Relationship state and social actions

The existing relationship endpoint is viewer-specific and `private, no-store`. Reuse it when a profile action needs current relationship state.

For multiple search/suggestion cards, avoid N+1 calls to `/accounts/:id/relationship`. Prefer a safe batched viewer-specific relationship summary computed in the discovery/suggestion response, or another measured approach. Do not make the public profile response cache viewer-specific.

Ensure Add Friend behaviour respects:
- Already friends.
- Request sent.
- Request received (show Accept/Decline or link to requests).
- Decline cooldown.
- Blocking either direction.
- Unauthenticated visitor.
- Current account is target account.

Use existing friendship service logic as the source of truth.

---

# 5. Proposed frontend architecture

## 5.1 Reuse existing API client

Extend `src/api.ts` with only the new calls and TypeScript types. Keep API request construction in the existing API client rather than calling `fetch` directly from pages.

Possible methods:
- `getPeopleSuggestions(params)`
- `searchPeople(params)`

Use the current `FriendshipListResponse` pagination conventions unless the backend standard has changed.

A shared account-card type may be introduced if the same fields are used by friends, recommendations and search. Do not duplicate account summary interfaces under slightly different names.

## 5.2 Shared components

Inspect existing components before adding new ones. Suggested reusable components:

### Account card
A small account-level card showing:
- Avatar with a robust fallback.
- Display name.
- Player/Coach role labels (both where applicable).
- Public location only if included by the safe API DTO.
- Optional mutual-friend count.
- Link to `/profiles/${slug || id}`.
- Contextual action (Add Friend, Requested, Friends, etc.).

The card should not independently fetch the public profile or relationship state for every result.

### Social section
A reusable homepage section wrapper may handle:
- Title.
- Optional count.
- Empty state.
- Loading state.
- "See all" link.

Keep the actual friends/suggestion/search data logic in clear feature hooks or page components.

### Search input
Reuse an existing search component if available. If none exists, create a small controlled input with:
- Clear action.
- Accessible label.
- Debounce at page/hook level.
- Loading feedback.
- Minimum query length guidance.

### Pagination
Reuse current pagination if it is already shared. Avoid copying a slightly different pagination control into each new page.

## 5.3 Homepage integration

Modify `src/pages/Home.tsx` with minimal disturbance.

Suggested sections:
1. My Friends preview.
2. People You May Know preview.
3. Find People quick search.

The implementation agent should inspect the full rendered Home layout, current breakpoints, and mobile bottom navigation before choosing placement.

Use independent loading/error states so a failure in social data does not break weather, agenda, location detection or the rest of Home.

For users who are not authenticated:
- Do not call authenticated friends/suggestions endpoints.
- Either hide private social previews or show a clear sign-in prompt.
- Public people search may be available to anonymous users only if the API explicitly supports it safely. Otherwise gate it consistently with the product decision.

For users with zero friends:
- Show a useful empty state and a link to discover people.
- Do not show an empty blank container.

For users with no suggestions:
- Show a simple empty state or omit the section.
- Do not invent fake suggestions.

## 5.4 People discovery page

Add `/people` only after checking for a newer route/page that already serves this purpose.

The page should:
- Be responsive.
- Use server-side search and pagination.
- Offer `All`, `Players`, `Coaches` filters only if the API supports them.
- Display one account card per person.
- Link to the existing public profile.
- Show relationship-aware actions without exposing hidden relationship data.
- Have loading, empty, error and retry states.
- Avoid issuing requests for every keystroke (debounce and cancel/ignore stale requests).
- Keep query/filter/page state in URL search parameters where consistent with existing app patterns.

Add a People/Discover navigation item only if the current sidebar structure and product hierarchy support it. Avoid duplicating Friends or Friend Requests navigation.

## 5.5 Fix existing social UI defects

- Wire `Friends.tsx` Unfriend to `api.endFriendship`.
- Consolidate duplicate request loading effects in `FriendRequests.tsx`.
- Review all social list pages for local-only search that appears to promise global search.
- Review duplicated loading, error, empty, pagination and card markup.
- Keep existing routes and page responsibilities stable.

---

# 6. Implementation phases and AI-agent prompts

Each phase prompt is intended to be run by an AI coding agent with access to both repositories. Run the audit phase before implementation. Do not let the agent skip repository inspection because this document contains suggested paths.

## Phase 0 — Fresh repository audit and baseline

### Objective
Establish the exact current state of both repositories and compare it with this plan. This is mandatory before coding.

### Prompt

> You are working on BeachVolleyballHub, a React/Vite/TypeScript frontend and Rails API.
>
> Repositories:
> - `romalopes/beachvolleyballhub_frontend`
> - `romalopes/beachvolleyballhub_api`
>
> Task: perform a complete, read-only audit for the proposed homepage People & Connections feature. Do not modify code.
>
> Inspect both repositories, not just the files named in this plan. Read the current social implementation, public-profile implementation, homepage, account identity models, routes, policies, API clients, tests, fixtures, migrations, and any existing discovery/search functionality.
>
> Specifically inspect:
> - `Friendship`, `AccountFollow`, `AccountBlock`, `SocialGraph`
> - Friendship/follow/block services, controllers, policies and payload concerns
> - `Account`, `AccountProfile`, `PlayerProfile`, `CoachProfile`, `ContactDetail`, account/user ownership and claim status
> - `PublicProfilesController`, profile policies, public serialization, slug resolution and cache headers
> - Account locations and their visibility rules
> - Existing `/accounts/search`, player/coach search and any people/member search
> - `Home.tsx`, `Friends.tsx`, `FriendRequests.tsx`, `Followers.tsx`, `Following.tsx`, `BlockedAccounts.tsx`
> - `App.tsx`, `nav-config.ts`, `api.ts`, public profile components and social action components
> - Current test files, test commands, fixtures and known baseline failures
>
> Produce an audit report with:
> 1. Exact branch and commit SHA for both repositories.
> 2. Existing functionality that can be reused.
> 3. Existing functionality that is incomplete or broken.
> 4. Duplicate models, methods, DTOs, components, API calls or page logic.
> 5. Search endpoints and their authorization/data eligibility.
> 6. Profile visibility and block/privacy enforcement.
> 7. Account/PlayerProfile/CoachProfile cardinality and unclaimed-account rules.
> 8. Existing query/pagination conventions and indexes relevant to recommendations/search.
> 9. Frontend route/navigation and homepage layout constraints.
> 10. Test baseline, including failures that predate this work.
> 11. A file-by-file proposal identifying reuse, modification, creation and deletion (deletion only if clearly safe).
>
> Explicitly compare the findings with this document. Mark each proposal `confirmed`, `already exists`, `not applicable`, `conflicts with current code`, or `requires product decision`.
>
> Do not implement anything. Do not invent repository findings. Cite exact file paths and relevant classes/methods in the report.

### Deliverables
- `PHASE_00_AUDIT_REPORT.md`
- Updated implementation proposal.
- Current test baseline and exact commands.

### Acceptance criteria
- Both repos inspected.
- No code modified.
- All relevant current implementations and duplication documented.
- No endpoint/model proposed before the audit checks for an existing equivalent.

---

## Phase 1 — Product rules, DTO contract and API design

### Objective
Resolve the few product decisions and define one stable account-card contract before implementing search/recommendations.

### Decisions to confirm

1. **Private profile discovery:** Recommended: only publicly visible AccountProfiles appear in general people search and friends-of-friends suggestions. If a different choice is desired, document the privacy implications.
2. **Accounts without AccountProfile:** Decide eligibility using current onboarding/claim rules. Never expose contact details as a fallback.
3. **Anonymous people search:** Decide whether search is authenticated-only. Recommended MVP: authenticated members only, unless there is a clear public acquisition requirement.
4. **Dismiss suggestions:** Recommended MVP: no persistent dismissal model. A sent request or accepted friendship naturally removes a candidate.
5. **Location:** Do not add location ranking/filtering in MVP. Only return a location if already public and needed for the card.
6. **Role filters:** Include Player and Coach filters if the account's active, non-merged profiles support them. A dual-role account remains one result.

### Prompt

> Based on the completed Phase 0 audit, define the smallest safe API and frontend contract for People & Connections.
>
> Do not implement code yet.
>
> Define:
> - One account-card DTO reusable by friends preview, suggestions and people search where practical.
> - Exact account eligibility rules.
> - Public/private profile handling.
> - Unclaimed/staff-created account exclusion.
> - Role aggregation and deduplication.
> - Search parameters, minimum query length, maximum length and pagination.
> - Friends-of-friends recommendation rules and deterministic ranking.
> - How the existing friendship state and cooldown affect actions.
> - How blocks are enforced in both directions.
> - Whether the response includes batched viewer relationship state.
> - Cache-control requirements.
> - Error/empty-state behaviour.
>
> Inspect existing DTO and pagination conventions and follow them. Do not introduce a serializer gem or new architectural layer if the repository does not use one.
>
> Produce a proposed API contract, data-flow diagram, security matrix and file-level implementation plan. Highlight unresolved owner decisions instead of silently assuming them.

### Acceptance criteria
- One canonical account identity per result.
- No duplicate Player/Coach accounts.
- No private fields in list DTOs.
- No reuse of privileged roster search.
- No new social relationship model.
- API and frontend contract agreed before implementation.

---

## Phase 2 — API member discovery/search

### Objective
Implement safe member search without weakening the existing staff/roster search endpoint.

### Prompt

> Implement the approved public/member discovery search API using the Phase 0 audit and Phase 1 contract.
>
> Requirements:
> - Reuse existing account/profile query patterns where safe.
> - Do not change the authorization of `AccountsController#search`; it is a content-manager roster search and may include unclaimed accounts.
> - Search eligible member Accounts only.
> - Respect public profile visibility.
> - Exclude accounts blocked in either direction.
> - Exclude unclaimed/staff-created roster records.
> - Return one result per Account, even if it has multiple active PlayerProfiles or CoachProfiles.
> - Support approved role filters.
> - Use safe case-insensitive matching and escape SQL wildcard input.
> - Enforce minimum/maximum query length and page-size limits.
> - Use deterministic ordering and server-side pagination.
> - Preload/aggregate card data to avoid N+1 queries.
> - Return only the approved compact account-card DTO.
> - Do not return email, phone, address, date of birth, private locations, or private profile data.
>
> Follow existing Rails controller, policy, service/query-object and error conventions. Add only the smallest justified abstraction.
>
> Add Minitest coverage for:
> - Anonymous/authenticated access according to the approved decision.
> - Public and private profiles.
> - Unclaimed and ineligible accounts.
> - Name and username/slug search.
> - Player-only, coach-only and dual-role accounts.
> - Duplicate prevention.
> - Blocks in both directions.
> - Query escaping and invalid/short/long terms.
> - Pagination and stable ordering.
> - No private fields in JSON.
> - Query efficiency/N+1 behaviour.
>
> Update API documentation and route tests. Do not add frontend code in this phase.

### Acceptance criteria
- Existing roster search behaviour unchanged.
- Search returns only eligible member accounts.
- One account appears once.
- Privacy and block rules are enforced server-side.
- Tests cover both positive and negative cases.

---

## Phase 3 — Friends-of-friends recommendations API

### Objective
Provide a simple, explainable recommendation list based primarily on mutual friends.

### Prompt

> Implement friends-of-friends recommendations using the existing IDENTITY-277 social graph.
>
> First inspect current friendship scopes, SocialGraph helpers, canonical pair indexes, account eligibility and the Phase 2 account-card DTO.
>
> Do not create a new friendship/follow/block model.
>
> For the current Account:
> 1. Derive accepted friends.
> 2. Derive candidates who are accepted friends of those friends.
> 3. Count distinct mutual friends.
> 4. Exclude the current account.
> 5. Exclude accepted friends.
> 6. Exclude pending requests in either direction.
> 7. Exclude candidates who cannot currently be requested because of the existing decline cooldown.
> 8. Exclude blocks in either direction.
> 9. Exclude ineligible, unclaimed or private accounts according to the approved eligibility contract.
> 10. Deduplicate by Account.
> 11. Order by mutual-friend count descending and use a deterministic tie-breaker.
>
> Return the account-card DTO, mutual friend count and safe viewer-specific relationship/action state. Do not expose the identities of mutual friends unless a separate existing privacy rule permits it.
>
> Performance:
> - Use database aggregation rather than loading the full graph into Ruby.
> - Avoid N+1 queries.
> - Use distinct mutual counts.
> - Paginate after grouping/ranking.
> - Apply a maximum page size.
> - Inspect query plans and add only justified indexes.
>
> Do not implement persistent suggestion dismissal unless Phase 1 explicitly approved it.
>
> Add Minitest coverage for all inclusion/exclusion rules, reverse-direction requests, multiple mutual friends, dual-role accounts, blocks, cooldown, pagination, deterministic ordering and query performance.
>
> Document the ranking and why each exclusion exists.

### Acceptance criteria
- Suggestions are explainable and reproducible.
- No current friend/request/block is recommended.
- Mutual count is distinct.
- No duplicate account cards.
- No graph-wide Ruby loading or N+1 query pattern.

---

## Phase 4 — Frontend discovery API client and reusable account card

### Objective
Add typed client support and reusable UI without rewriting existing social pages.

### Prompt

> Implement frontend support for the approved Phase 2 and Phase 3 API contracts.
>
> Inspect `src/api.ts`, existing `AccountSummary`, `FriendshipSummary`, `PublicProfileData`, `RelationshipState`, profile links and `SocialActions.tsx`.
>
> Requirements:
> - Add typed API methods for people search and suggestions.
> - Reuse the existing API transport/auth/error handling.
> - Avoid direct fetch calls inside components.
> - Create or extend one compact account-card DTO type rather than duplicating similar types.
> - Create a reusable account card only if it reduces real duplication.
> - Support avatar fallback and accessible image text.
> - Show both Player and Coach labels when an account has both.
> - Show mutual-friend count only when returned by the API.
> - Link to `/profiles/${slug || id}` using the existing contract.
> - Render relationship-aware actions using the existing social API methods and safe state.
> - Do not fetch relationship state separately for every card if the list endpoint already returns safe batched state.
> - Handle pending received/sent requests, accepted friendship, cooldown and blocked state correctly.
> - Keep public profile navigation as the single profile destination.
>
> Add Vitest tests for the API client mapping and account card behaviour. Do not implement the homepage or discovery page yet.

### Acceptance criteria
- No duplicated API transport.
- No one-request-per-card relationship loading.
- Correct dual-role presentation.
- Correct profile URL.
- Accessible loading/action/error behaviour.

---

## Phase 5 — Homepage People & Connections

### Objective
Integrate compact social previews into the existing homepage without disrupting its dashboard features.

### Prompt

> Update `src/pages/Home.tsx` to include People & Connections.
>
> First inspect the entire current Home component and its tests. Preserve all existing weather, geolocation, location search, Places to Play, Upcoming Agenda, calendar and volleyball-resource behaviour.
>
> Add:
>
> **My Friends**
> - Fetch from the existing accepted-friend endpoint with a small page size (suggested maximum 8).
> - Reuse the account card.
> - Link to `/friends`.
> - Show a useful empty state with a link to discover people.
>
> **People You May Know**
> - Fetch from the new recommendations endpoint (suggested maximum 5).
> - Show mutual-friend count.
> - Use existing friendship actions and relationship state.
> - Link to `/people` for more.
>
> **Find People**
> - Add a compact search field.
> - Search the approved discovery endpoint.
> - Show a small result preview or navigate to `/people?q=...`.
> - Avoid duplicate search logic if the full discovery page can own the query state.
>
> **Friend requests**
> - Decide whether to show a small preview/count using existing `getPendingFriendRequestCount` and/or request list.
> - Do not create another request state store or notification mechanism.
>
> UX:
> - Keep sections compact and responsive.
> - Use independent loading/error states.
> - Social API failure must not break the rest of Home.
> - Do not call authenticated social endpoints for logged-out users.
> - Avoid unnecessary requests on every Home render.
> - Respect current feature flags and mobile layout.
> - Use the existing design system and avoid introducing a new visual language.
>
> Add/extend Home tests for authenticated, unauthenticated, no-friends, no-suggestions, API failure, loading and responsive rendering. Confirm the page still renders all existing dashboard content.

### Acceptance criteria
- Existing Home functionality remains intact.
- Social sections fail independently.
- Empty states are helpful.
- No duplicate network requests on ordinary rerenders.
- Mobile and desktop layouts remain usable.

---

## Phase 6 — People discovery page and navigation

### Objective
Provide a complete member search/discovery destination.

### Prompt

> Implement the `/people` discovery page.
>
> Before coding, confirm no current route/page already provides equivalent functionality and inspect current route guards, nav groups, query-string patterns and page styles.
>
> Requirements:
> - Authenticated access for the MVP unless Phase 1 approved public search.
> - Search by approved account name and username/slug fields.
> - All / Players / Coaches filters where supported by the API.
> - Server-side pagination.
> - Debounce search and cancel/ignore stale responses.
> - Keep search/filter/page state in URL query parameters where consistent with existing app patterns.
> - One result per Account.
> - Reuse the account card and social actions.
> - Link to existing `/profiles/:slug`.
> - Show mutual friends only for recommendation results, not invent it for arbitrary search results.
> - Loading, empty, error, retry and no-match states.
> - Avoid loading all members at once.
> - Do not show private location or contact data.
>
> Add a People/Discover navigation link only after checking the existing Social sidebar group. Do not rename or duplicate Friends, Friend Requests, Followers, Following or Blocked.
>
> Add Vitest tests for query changes, filters, pagination, debounce/stale response behaviour, empty/error states, duplicate accounts and profile navigation.

### Acceptance criteria
- Search is server-side.
- URL state can be shared/reloaded.
- No duplicated profile results.
- Social action state is correct.
- Existing social navigation remains coherent.

---

## Phase 7 — Existing social UI cleanup and integration fixes

### Objective
Fix confirmed gaps and remove only useful duplication.

### Prompt

> Review and improve the existing social management pages after the new People & Connections flow is integrated.
>
> Confirmed items to address:
>
> 1. `src/pages/Friends.tsx`: implement the existing Unfriend button using `api.endFriendship`. Handle confirmation, pending state, errors and list refresh/removal.
> 2. `src/pages/FriendRequests.tsx`: consolidate duplicate tab-triggered fetch effects so tab changes do not issue duplicate requests. Preserve URL tab state and pagination.
> 3. Review Friends, Followers, Following and Blocked search behaviour. Search currently appears to filter only the currently fetched page in at least Friends and Followers. Do not label this as complete global search. Either add safe server-side filtering where justified or clearly scope the UI search to the loaded page.
> 4. Identify repeated loading/error/empty/pagination/account-card markup. Extract small reusable components/hooks only where this improves consistency and does not create a generic component with many domain conditionals.
> 5. Check whether social list DTOs and public profile cards can share the new account-card type without exposing private data.
> 6. Verify all links use the account slug/id profile route consistently.
>
> Preserve existing social product rules and API behaviour. Do not refactor unrelated pages or CSS.
>
> Add focused Vitest tests for each corrected behaviour. Keep existing page routes stable.

### Acceptance criteria
- Unfriend works through the existing API.
- Request tab changes do not trigger duplicate fetches.
- Search semantics are honest and correct.
- Shared components reduce actual duplication.
- No change to relationship semantics.

---

## Phase 8 — Security, privacy, performance and regression audit

### Objective
Verify that discovery does not become a privacy bypass or degrade the social graph.

### Prompt

> Perform a final cross-repository security and regression audit for People & Connections.
>
> Test the complete behaviour from API request to frontend action.
>
> Security/privacy cases:
> - Private AccountProfile excluded from discovery according to approved policy.
> - No private profile sections in cards.
> - No private location in cards.
> - No email, phone, address or date of birth in search/recommendation payloads.
> - Unclaimed/staff roster accounts excluded.
> - Blocker cannot discover/interact with blocked account and vice versa according to the established block policy.
> - Following does not grant friends-only visibility.
> - Friendship does not grant access to private sections.
> - Public profile cache never contains viewer-specific relationship state.
> - Relationship endpoint remains private/no-store.
> - Account ID/slug tampering cannot access another member's private data.
>
> Social correctness:
> - Existing friends are excluded from suggestions.
> - Pending requests in either direction are excluded.
> - Decline cooldown is respected.
> - Cancelled requests do not incorrectly trigger cooldown.
> - Mutual friends are counted distinctly.
> - Dual-role accounts appear once.
> - Blocking cleanup remains transactional and unblocking does not restore deleted relationships.
> - Silencing affects notification delivery only.
>
> Performance:
> - No N+1 account/profile/avatar queries.
> - No per-card relationship endpoint requests.
> - Search and suggestions are paginated.
> - Query plans are reviewed with representative data.
> - Indexes are justified by measured query patterns.
>
> Frontend:
> - Mobile and desktop.
> - Logged-in and logged-out.
> - Empty/loading/error/retry states.
> - Stale search responses.
> - No broken existing Home widgets.
> - Existing public profile links and social actions work.
>
> Run all relevant API and frontend tests, build, lint and type checks available in the repositories. Compare results with the Phase 0 baseline and separate pre-existing failures from regressions introduced by this work.
>
> Produce a final audit report with exact commands, results, known limitations and any deferred work. Do not claim success for checks that were not run.

### Acceptance criteria
- Privacy and block rules are tested at API level.
- Performance is measured, not assumed.
- Existing functionality is regression-tested.
- Baseline failures are distinguished from new failures.

---

## Phase 9 — Documentation and delivery

### Objective
Leave maintainable documentation and a clear implementation handoff.

### Prompt

> Complete implementation documentation for People & Connections.
>
> Document:
> - Final architecture and decisions.
> - Reused models, services, routes, API methods and components.
> - New/changed files in both repositories.
> - API endpoint contracts and example payloads.
> - Search eligibility and privacy rules.
> - Recommendation algorithm and exclusions.
> - Ranking and pagination.
> - Cache behaviour.
> - Frontend routes and navigation.
> - Tests and exact results.
> - Performance/index decisions.
> - Known limitations and deferred enhancements.
> - Differences from the original proposal and reasons.
>
> Do not leave obsolete proposal text presented as implemented behaviour. Clearly label implemented, deferred and future ideas.
>
> Include a short manual QA checklist for the owner.

### Acceptance criteria
- Documentation matches the actual code.
- New endpoints and types are described.
- All test outcomes are factual.
- Deferred work is clearly separated.

---

# 7. Cross-cutting test matrix

| Area | Scenario | Expected result |
|---|---|---|
| Identity | Account has PlayerProfile only | One Player card |
| Identity | Account has CoachProfile only | One Coach card |
| Identity | Account has both profiles | One card with both roles |
| Identity | Multiple active profiles of same role | Still one Account result |
| Eligibility | Unclaimed roster record | Not discoverable |
| Visibility | Public profile | Eligible according to approved rules |
| Visibility | Private profile | Excluded from discovery by recommended MVP rule |
| Privacy | Private location | Never returned |
| Privacy | Contact details | Never returned |
| Friends | Accepted friendship | Appears in My Friends |
| Friends | Pending request | Does not appear as friend |
| Suggestions | One mutual friend | Candidate may appear |
| Suggestions | Multiple mutual friends | Distinct count and higher rank |
| Suggestions | Candidate already friend | Excluded |
| Suggestions | Pending request either direction | Excluded |
| Suggestions | Declined within cooldown | Excluded or non-requestable per approved contract |
| Suggestions | Cancelled request | No decline cooldown |
| Blocks | Viewer blocked target | Excluded |
| Blocks | Target blocked viewer | Excluded |
| Search | Partial name | Matching eligible accounts |
| Search | Slug/username | Matching eligible account |
| Search | SQL wildcard characters | Safely escaped |
| Search | Too-short query | Validation/empty response per contract |
| Search | Role filter | Correct account-level results |
| Pagination | Same query/page | Stable ordering |
| Actions | Add friend | Existing request service and state |
| Actions | Accept received request | Existing friendship accepted |
| Actions | Unfriend | Existing end-friendship service |
| Profile | Click account card | Existing `/profiles/:slug` route |
| Cache | Anonymous public profile | Public cache only for public profile |
| Cache | Viewer relationship | Private no-store |
| Frontend | Logged out | No authenticated social API calls |
| Frontend | Social endpoint failure | Other Home dashboard sections still work |
| Frontend | Rapid search typing | Stale results do not overwrite latest query |
| Frontend | Empty network | Useful empty state |
| Frontend | Mobile | Cards/actions remain usable |

---

# 8. Performance and implementation guidance

## 8.1 Avoid expensive graph traversal

The friends-of-friends query is a two-hop relationship query. Use the canonical account IDs and accepted friendship rows. Do not introduce recursive graph traversal, external recommendation services or AI ranking for the first release.

Potential indexes should be chosen after inspecting current migrations/schema. Check indexes that support:
- accepted friendships by requester and recipient;
- canonical pair uniqueness and active status;
- account/profile eligibility;
- account slug;
- account-to-player/coach profile associations.

Do not add indexes that duplicate existing indexes.

## 8.2 Avoid N+1 requests

The homepage should not:
- Fetch each friend's public profile separately.
- Fetch each suggested member's relationship state separately.
- Fetch each avatar through a separate metadata endpoint if the existing card payload can safely include its URL.

Prefer a compact card payload with the necessary safe data preloaded/aggregated.

## 8.3 Search performance

- Debounce client input.
- Ignore or abort stale requests.
- Enforce server page size.
- Avoid unbounded `%query%` searches without checking index strategy and data size.
- Consider PostgreSQL trigram/full-text search only if the audit and query plan show it is warranted.
- Do not add a search engine dependency for a small initial member directory.

## 8.4 Homepage resilience

Social data is supplemental to the existing homepage. A failed suggestion request must not prevent:
- Weather from loading.
- Location detection.
- Places to Play.
- Upcoming Agenda.
- Existing volleyball resources.

Use independent request state and avoid one `Promise.all` that makes the entire homepage depend on the social endpoints.

---

# 9. Future enhancements (not MVP)

Only consider after the MVP has usage data:
- Shared tournament participation.
- Shared organisations or groups.
- Shared training activities.
- Same public base/current location.
- Recently joined members.
- Persistent dismiss suggestions.
- More advanced recommendation ranking.
- Suggested coaches or training partners as separate curated categories.

These must not silently enter the MVP scope.

---

# 10. Final implementation checklist

## Audit and architecture
- [ ] Fresh audit completed for both current `main` branches.
- [ ] Existing social models/endpoints reused.
- [ ] Existing profile and account identity rules preserved.
- [ ] Search eligibility and private-profile decision documented.
- [ ] API DTO agreed before implementation.

## API
- [ ] Public member search implemented separately from roster search.
- [ ] Friends-of-friends endpoint implemented.
- [ ] Account deduplication and role aggregation correct.
- [ ] Pending/accepted/cooldown/block exclusions correct.
- [ ] Pagination and deterministic ordering.
- [ ] No private fields or locations.
- [ ] No N+1 queries.
- [ ] Minitest coverage added.

## Frontend
- [ ] Typed API methods added.
- [ ] Shared account card reused.
- [ ] Homepage Friends preview.
- [ ] Homepage People You May Know preview.
- [ ] Homepage Find People entry point.
- [ ] `/people` route and page.
- [ ] Existing public profile route reused.
- [ ] Existing social actions reused.
- [ ] Unfriend TODO completed.
- [ ] Friend Requests duplicate fetching fixed.
- [ ] Search/pagination semantics correct.
- [ ] Vitest coverage added.
- [ ] Mobile and desktop checked.

## Regression and delivery
- [ ] Existing Home functionality preserved.
- [ ] Existing social routes preserved.
- [ ] API security and privacy tests pass.
- [ ] API tests and frontend tests run.
- [ ] Build, lint and type checks run.
- [ ] Baseline failures separated from regressions.
- [ ] Final implementation documentation updated.

---

# 11. Final recommendation

Implement the feature in this order:

1. Audit and baseline.
2. Agree the account-card DTO and discovery privacy rules.
3. Implement safe member search.
4. Implement friends-of-friends recommendations.
5. Add shared frontend card/API support.
6. Integrate the homepage.
7. Add `/people`.
8. Fix existing social UI defects and remove justified duplication.
9. Run security/performance/regression testing.
10. Document the final implementation.

The biggest risk is not the UI. It is accidentally creating a second member directory or exposing roster/private account data through an endpoint that was originally designed for staff. Keep discovery account-based, privacy-aware and built on the existing social graph.
