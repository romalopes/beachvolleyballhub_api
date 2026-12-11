# BeachVolleyballHub — Homepage People & Connections
## Repository-audited implementation plan

**Prepared:** 13 December 2026
**Repositories:**
- Frontend: `romalopes/beachvolleyballhub_frontend` — React, Vite, TypeScript, React Router, Vitest
- API: `romalopes/beachvolleyballhub_api` — Rails API, Pundit, Minitest

**Feature objective:** Improve the homepage (`/`) with a compact People & Connections experience containing:
1. My Friends
**1. Executive Recommendation**

Build on the existing IDENTITY-277 Friends & Followers implementation and IDENTITY-281 Public Profiles implementation. Do not rebuild social relationships, public profiles, social actions, notifications, or existing management pages.

The new work is primarily:
- A homepage composition that reuses existing social capabilities
- A dedicated People discovery page and API search endpoint
- A friends-of-friends recommendation query/service and API endpoint
- Shared account-card/list presentation where the current code has duplicated markup
- Fixes to confirmed incomplete or inefficient existing social UI behaviour

The central identity is **Account**, not PlayerProfile or CoachProfile. One Account may own both a player profile and a coach profile. Discovery must return one result per Account and may show both role labels on the same card.

**1.1 Proposed User Experience**

Homepage `/`:
- **My Friends:** small preview, suggested maximum 8
- **People You May Know:** small preview, suggested maximum 5
- **Find People:** a compact search input and a link to full discovery
- **Friend requests:** optionally surface a small pending-request preview or count using existing request data/badge. Do not create a second request system.

Dedicated pages:
- `/friends`: existing complete friends management page
- `/friend-requests`: existing received/sent request management page
- `/followers`, `/following`, `/blocked`: existing management pages
- `/people`: proposed new people discovery/search page
- `/profiles/:slug`: existing public profile destination

The home page is already a substantial dashboard with weather, locations, places to play, agenda and volleyball resources. The social section should be compact, responsive and positioned after the most important existing dashboard content unless the current layout audit suggests a better location. Do not turn the homepage into a social news feed or displace the weather/training/tournament experience.

**1.2 Product Principles**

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
2. People You May Know (friends of friends)
3. Find People (member search and public-profile navigation)


## 1.3 Proposed API Design Overview

These are proposed contracts, not pre-approved endpoint requirements. The agent must first inspect existing conventions, pagination format, error format, query objects and route organisation.

### 1.3.1 Friends Preview

Prefer reusing the existing accepted-friend list endpoint with a small `per_page` value (for example 8). Do not create a second endpoint solely for the homepage if the existing endpoint supports the required compact result.

If the existing payload is too large or lacks a safe reusable card DTO, consider a dedicated lightweight response only after measuring the actual response and explaining why reuse is insufficient.

### 1.3.2 Friends-of-Friends Recommendations

Suggested endpoint: `GET /api/v1/account/people/suggestions`

Suggested parameters:
- `page` or cursor, following the repository's pagination convention
- `per_page` with a server-enforced maximum
- Optional exclusion/dismissal state only if the product decision and persistence approach are agreed

Suggested response includes account data, mutual_friends_count, and relationship state.

### 1.3.3 Public Member Search

Suggested endpoint: `GET /api/v1/people` or `GET /api/v1/account/people/search`

Choose one route after reviewing API conventions. Do not create both.

Suggested parameters: `q` (with min/max length), `role` (`player`, `coach`, `all`), `page` / `per_page`.

Suggested response includes account data, roles, and safe fields only.

### 1.3.4 Relationship State and Social Actions

The existing relationship endpoint is viewer-specific and `private, no-store`. Reuse it when a profile action needs current relationship state.

For multiple search/suggestion cards, avoid N+1 calls to `/accounts/:id/relationship`. Prefer a safe batched viewer-specific relationship summary computed in the discovery/suggestion response.

Ensure Add Friend behaviour respects: already friends, request sent, request received, decline cooldown, blocking either direction, unauthenticated visitor, current account is target account.

Use existing friendship service logic as the source of truth.

### 1.3.5 Frontend Architecture Overview

Extend `src/api.ts` with only the new calls and TypeScript types. Keep API request construction in the existing API client rather than calling `fetch` directly from pages.

Possible methods: `getPeopleSuggestions(params)`, `searchPeople(params)`.

A shared account-card type may be introduced if the same fields are used by friends, recommendations and search. Do not duplicate account summary interfaces under slightly different names.

Suggested reusable components:
- Account card: shows avatar, display name, Player/Coach labels, optional mutual-friend count, link to `/profiles/${slug || id}`, contextual action
- Social section: handles title, count, empty state, loading state, "See all" link
- Search input: controlled input with debounce at page/hook level
- Pagination: reuse current pagination if already shared

Modify `src/pages/Home.tsx` with minimal disturbance. Use independent loading/error states so a failure in social data does not break weather, agenda, location detection or the rest of Home.

For unauthenticated users: do not call authenticated friends/suggestions endpoints. Either hide private social previews or show a clear sign-in prompt.

## 1.4 Scope and Non-Goals

### 1.4.1 In Scope

- Homepage social preview
- My Friends preview
- Friends-of-friends recommendations
- Member search/discovery
- Public profile navigation
- Account-level role labels (Player, Coach, or both)
- Safe display of public avatar/name/location only where the current public DTO permits it
- Existing friendship action integration
- Reuse of existing social pages and notifications
- Performance, privacy and regression tests

### 1.4.2 Out of Scope for This Implementation

- New friendship/follow/block models
- A new messaging/chat system
- A social feed or posts
- AI-powered recommendations
- External Facebook/Instagram contact import
- Automatic friend creation based on tournament participation
- Automatic following when a friendship is accepted
- New profile visibility levels
- Granting friends access to private sections or private locations
- Rebuilding public profile pages
- Replacing existing social navigation
- Rewriting the entire homepage

### 1.4.3 Suggested MVP Limits

Homepage:
- Up to 8 friends
- Up to 5 recommendations
- Search input with a link to `/people`

Dedicated `/people` page:
- Search by display name/name and username/slug where supported by current account identity data
- Optional Player and Coach filters, with a dual-role account still appearing once
- Server-side pagination
- View Profile action
- Add Friend action where the relationship state permits it

Avoid adding skill, location, organisation and tournament filters until the audit confirms the data can be queried safely and efficiently. These are potential later enhancements, not MVP requirements.

For users with zero friends: show a useful empty state and a link to discover people. Do not show an empty blank container.

For users with no suggestions: show a simple empty state or omit the section. Do not invent fake suggestions.

### Phase 5 — Homepage People & Connections

**Objective:** Integrate compact social previews into the existing homepage without disrupting its dashboard features.

**Prompt:** 

> Update `src/pages/Home.tsx` to include People & Connections.
> 
> First inspect the entire current Home component and its tests. Preserve all existing weather, geolocation, location search, Places to Play, Upcoming Agenda, calendar and volleyball-resource behaviour.
> 
> **Add:**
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
> **UX:**
> - Keep sections compact and responsive.
> - Use independent loading/error states.
> - Social API failure must not break the rest of Home.
> - Do not call authenticated social endpoints for logged-out users.
> - Avoid unnecessary requests on every Home render.
> - Respect current feature flags and mobile layout.
> - Use the existing design system and avoid introducing a new visual language.
> 
> **Add/extend Home tests** for authenticated, unauthenticated, no-friends, no-suggestions, API failure, loading and responsive rendering. Confirm the page still renders all existing dashboard content.
> 
> **Acceptance criteria:**
> - Existing Home functionality remains intact.
> - Social sections fail independently.
> - Empty states are helpful.
> - No duplicate network requests on ordinary rerenders.
> - Mobile and desktop layouts remain usable.
**Status:** This is a proposed, repository-informed implementation plan. It is not an instruction to implement every proposed file or endpoint exactly as written. The implementation agent must inspect the current branch and complete repositories before changing code, identify newer changes, inconsistencies, duplication and better existing abstractions, then adapt the plan.

### Phase 6 — People Discovery Page and Navigation

**Objective:** Add `/people` discovery page with server-side search and pagination.

**Prompt:** 

> Add `/people` only after checking for a newer route/page that already serves this purpose.
> 
> **The page should:**
> - Be responsive.
> - Use server-side search and pagination.
> - Offer `All`, `Players`, `Coaches` filters only if the API supports them.
> - Display one account card per person.
> - Link to the existing public profile (`/profiles/:slug`).
> - Show relationship-aware actions without exposing hidden relationship data.
> - Have loading, empty, error and retry states.
> - Avoid issuing requests for every keystroke (debounce and cancel/ignore stale requests).
> - Keep query/filter/page state in URL search parameters where consistent with existing app patterns.
> 
> **Add a People/Discover navigation item** only if the current sidebar structure and product hierarchy support it. Avoid duplicating Friends or Friend Requests navigation.
> 
> **Add Vitest tests** for query changes, filters, pagination, debounce/stale response behaviour, empty/error states, duplicate accounts and profile navigation.
> 
> **Acceptance criteria:**
> - Search is server-side.
> - URL state can be shared/reloaded.
> - No duplicated profile results.
> - Social action state is correct.
> - Existing social navigation remains coherent.

### Phase 7 — Existing Social UI Cleanup and Integration Fixes

**Objective:** Fix confirmed gaps and remove only useful duplication.

**Prompt:** 

> Review and improve the existing social management pages after the new People & Connections flow is integrated.
> 
> **Confirmed items to address:**
> 
> 1. `src/pages/Friends.tsx`: implement the existing Unfriend button using `api.endFriendship`. Handle confirmation, pending state, errors and list refresh/removal.
> 
> 2. `src/pages/FriendRequests.tsx`: consolidate duplicate tab-triggered fetch effects so tab changes do not issue duplicate requests. Preserve URL tab state and pagination.
> 
> 3. Review Friends, Followers, Following and Blocked search behaviour. Search currently appears to filter only the currently fetched page in at least Friends and Followers. Do not label this as complete global search. Either add safe server-side filtering where justified or clearly scope the UI search to the loaded page.
> 
> 4. Identify repeated loading/error/empty/pagination/account-card markup. Extract small reusable components/hooks only where this improves consistency and does not create a generic component with many domain conditionals.
> 
> 5. Check whether social list DTOs and public profile cards can share the new account-card type without exposing private data.
> 
> 6. Verify all links use the account slug/id profile route consistently.
> 
> **Preserve existing social product rules and API behaviour.** Do not rewrite.
> 
> **Acceptance criteria:**
> - Unfriend button in Friends.tsx calls `api.endFriendship` and handles the response correctly.
> - FriendRequests.tsx has consolidated fetch lifecycle with no duplicate requests on tab changes.
> - Social list search is properly scoped (either server-side or clearly limited to loaded page).
> - Reused account-card type works across friends, suggestions and search without exposing private data.
> - All profile links use `account.slug || account.id` consistently.

### Phase 8 — Security, Privacy, Performance and Regression Audit

**Objective:** Verify that discovery does not become a privacy bypass or degrade the social graph.

**Prompt:** 

> Perform a final cross-repository security and regression audit for People & Connections.
> 
> **Test the complete behaviour** from API request to frontend action.
> 
> **Security/privacy cases:**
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
> **Social correctness:**
> - Existing friends are excluded from suggestions.
> - Pending requests in either direction are excluded.
> - Decline cooldown is respected.
> - Cancelled requests do not incorrectly trigger cooldown.
> - Mutual friends are counted distinctly.
> - Dual-role accounts appear once.
> - Blocking cleanup remains transactional and unblocking does not restore deleted relationships.
> - Silencing affects notification delivery only.
> 
> **Performance:**
> - No N+1 account/profile/avatar queries.
> - No per-card relationship endpoint requests.
> - Search and suggestions are paginated.
> - Query plans are reviewed with representative data.
> - Indexes are justified by measured query patterns.
> 
> **Frontend:**
> - Mobile and desktop.
> - Logged-in and logged-out.
> - Empty/loading/error/retry states.
> - Stale search responses.
> - No broken existing Home widgets.
> - Existing public profile links and social actions work.
> 
> **Run all relevant API and frontend tests**, build, lint and type checks available in the repositories. Compare results with the Phase 0 baseline and separate pre-existing failures from regressions introduced by this work.
> 
> **Produce a final audit report** with exact commands, results, known limitations and any deferred work. Do not claim success for checks that were not run.
> 
> **Acceptance criteria:**
> - Privacy and block rules are tested at API level.
> - Performance is measured, not assumed.
> - Existing functionality is regression-tested.
> - Baseline failures are distinguished from new failures.

### Phase 9 — Documentation and Delivery

**Objective:** Leave maintainable documentation and a clear implementation handoff.

**Prompt:** 

> Complete implementation documentation for People & Connections.
> 
> **Document:**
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
> **Do not leave obsolete proposal text presented as implemented behaviour.** Clearly label implemented, deferred and future ideas.
> 
> **Include a short manual QA checklist** for the owner.
> 
> **Acceptance criteria:**
> - Documentation matches the actual code.
> - New endpoints and types are described.
> - All test outcomes are factual.
> - Deferred work is clearly separated.

### Phase 10 — Cross-Cutting Test Matrix

| Area | Scenario | Expected Result |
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

---

# Appendix: Code Consistency Summary

## Confirmed Plan vs Code Matches (✅)

| Check | Code Reference | Status |
|---|---|---|
| Friendship model | `app/models/friendship.rb` | ✅ Reused |
| AccountFollow model | `app/models/account_follow.rb` | ✅ Reused |
| AccountBlock model | `app/models/account_block.rb` | ✅ Reused |
| SocialGraph concern | `app/models/concerns/social_graph.rb` | ✅ Reused |
| PublicProfilesController | `app/controllers/api/v1/public_profiles_controller.rb` | ✅ Reused |
| RelationshipsController | `app/controllers/api/v1/relationships_controller.rb` | ✅ Reused |
| FriendshipPayloads concern | `app/controllers/concerns/friendship_payloads.rb` | ✅ Reused |
| Account model has player_profiles/coach_profiles | `app/models/account.rb` | ✅ Reused |
| AccountProfile VISIBILITIES | `app/models/account_profile.rb` | ✅ Reused |
| `as_public_json` method | `app/models/account_profile.rb` | ✅ Reused |
| `/profiles/:slug` route | `config/routes.rb` + `src/App.tsx` | ✅ Reused |
| `AccountSummary` type | `src/api.ts` | ✅ Reused |
| `FriendshipSummary` type | `src/api.ts` | ✅ Reused |
| `RelationshipState` type | `src/api.ts` | ✅ Reused |
| `FollowSummary` type | `src/api.ts` | ✅ Reused |
| `BlockSummary` type | `src/api.ts` | ✅ Reused |
| All social routes in `App.tsx` | `src/App.tsx:861-899` | ✅ Reused |
| `nav-config.ts` Social group | `src/components/nav-config.ts:163-172` | ✅ Reused |
| Social management routes in `AuthenticatedRoute` | `src/App.tsx:861-899` | ✅ Reused |
| `api.ts` social methods | `src/api.ts:6040-6174` | ✅ Reused |
| Block mutual effects | `app/models/account_block.rb:19-25` | ✅ Reused |
| 30-day decline cooldown | `app/models/friendship.rb:21` | ✅ Reused |
| Canonical unordered pair | `app/models/friendship.rb:107-112` | ✅ Reused |
| `can_request_friendship_with?` | `app/models/concerns/social_graph.rb:113-118` | ✅ Reused |

## Plan vs Code Inconsistencies (⚠️ - Requires Action)

| Issue | Location | Plan Reference | Action |
|---|---|---|---|
| Friends.tsx Unfriend TODO | `src/pages/Friends.tsx:96-97` | Phase 7, Item A | Wire Unfriend to `api.endFriendship` |
| Friends search page-filter only | `src/pages/Friends.tsx:38-40` | Phase 7, Item C | Implement server-side scope or clarify UI search |
| FriendRequests duplicate fetches | `src/pages/FriendRequests.tsx:40-46` | Phase 7, Item B | Consolidate into one effect/callback |
| Repeated social list UI patterns | Multiple pages | Phase 7, Item D | Extract small reusable components/hooks |
| Profile card DTO mismatch | Throughout codebase | Phase 7, Item E | Review if single compact DTO can serve all use cases |
| Social tests baseline | IDENTITY-277 README | Phase 0, Section 2.5F | Re-run current suite; distinguish baseline from new |
| No people search API methods | `src/api.ts` | Phase 2, Phase 4 | Add `searchPeople` and `getPeopleSuggestions` methods |
| No `/people` page | No `src/pages/People*.tsx` | Phase 5, Phase 6 | Create people discovery page |
| No People/Discover nav item | `nav-config.ts` Social group | Phase 5, Section 5.4 | Conditionally add People/Discover item |
| Home has no social previews | `src/pages/Home.tsx` | Phase 5 | Integrate My Friends and People You May Know |
| Home test has no social tests | `src/pages/Home.test.tsx` | Phase 9 | Extend tests for social sections |

---
| Frontend | Mobile | Cards/actions remain usable |