# PHASE 00 — Fresh Repository Audit Report

**Date:** 14 December 2026  
**Auditor:** Implementation Agent  
**Repositories:** 
- `romalopes/beachvolleyballhub_frontend` (React, Vite, TypeScript, React Router, Vitest)
- `romalopes/beachvolleyballhub_api` (Rails API, Pundit, Minitest)

**Branch & Commit SHAs:**
- API: `f96172ab61312855802496aa950f844f0420c71e` (main)
- Frontend: `a088691ada7ed048d930f9ae3194984c84098657` (main)

---
## 1. Existing Social Architecture (IDENTITY-277)

### Models
- `Friendship` (`app/models/friendship.rb`): Stores request history with statuses `pending`, `accepted`, `declined`, `cancelled`, `ended`. Uses canonical unordered account pair (`account_a_id`, `account_b_id`) with partial unique index to prevent duplicate active relationships. Key predicates: `accepted?`, `pending?`, `active?`, `request_allowed?`, `other_account_for`, `latest_decline_sent_by`.
- `AccountFollow` (`app/models/account_follow.rb`): Simple follow model with `silenced_at` support. Predicates: `following?`, `followed_by?`, `silenced?`.
- `AccountBlock` (`app/models/account_block.rb`): Directional block with mutual effects. Predicates: `blocked?`, `blocked_by?`, `blocked_with?`.
- `SocialGraph` (`app/models/concerns/social_graph.rb`): Concern included in `Account` that provides all social graph checks: `friend_of?`, `blocked?`, `blocked_with?`, `can_follow?`, `can_request_friendship_with?`, `can_accept_friendship?`.

### Controllers
- `FriendshipsController` (`app/controllers/api/v1/friendships_controller.rb`): `create`, `index`, `accept`, `decline`, `cancel`, `destroy`. All require authentication.
- `FriendshipRequestsController` (`app/controllers/api/v1/friendship_requests_controller.rb`): `received`, `sent`, `count`. Gets pending requests.
- `AccountBlocksController` (`app/controllers/api/v1/account_blocks_controller.rb`): `create`, `index`, `destroy`. Blocks have mutual cleanup effects.
- `RelationshipsController` (`app/controllers/api/v1/relationships_controller.rb`): `show` - returns viewer-specific relationship state (`private, no-store`).
- `PublicProfilesController` (`app/controllers/api/v1/public_profiles_controller.rb`): `show`, `dashboard`, `player`, `coach`, `photos`, `videos`, `about`. Skip authentication, accessible to anonymous when profile is public. Cache: `public, max-age=60, stale-while-revalidate=30` for anonymous public; `private, no-store` for authenticated/viewer.

### Routes
- `POST /api/v1/friendships` - send friend request
- `GET /api/v1/friendships` - list accepted friendships
- `GET /api/v1/friendship_requests/received` - list pending received requests
- `GET /api/v1/friendship_requests/sent` - list pending sent requests
- `GET /api/v1/friendship_requests/count` - count pending received requests
- `POST /api/v1/friendships/:id/accept` - accept request
- `POST /api/v1/friendships/:id/decline` - decline request
- `POST /api/v1/friendships/:id/cancel` - cancel request
- `DELETE /api/v1/friendships/:id` - end friendship
- `POST /api/v1/account/follows` - follow account
- `GET /api/v1/account/follows/followers` - list followers
- `GET /api/v1/account/follows/following` - list following
- `POST /api/v1/account/follows/:id/silence` - silence follower
- `POST /api/v1/account/follows/:id/unsilence` - unsilence follower
- `POST /api/v1/account/blocks` - block account
- `GET /api/v1/account/blocks` - list blocks
- `DELETE /api/v1/account/blocks/:id` - unblock account
- `GET /api/v1/accounts/:account_id/relationship` - viewer relationship state

### Key Design Decisions (confirmed from IDENTITY-277)
- Central identity is `Account`, not `PlayerProfile` or `CoachProfile`
- Profile visibility is only `public` or `private` — no "friends" visibility level
- Block has mutual effects: blocking ends friendships, cancels pending requests, removes follows in both directions
- Unblocking does NOT restore removed relationships
- 30-day decline cooldown on friendships; cancellation does NOT trigger cooldown
- Canonical unordered pair prevents duplicate relationships in opposite directions
- Public profile cache is `private, no-store` for viewer-specific data

---
## 2. Frontend Social Implementation

### Key Files
- `src/pages/Friends.tsx` - Displays friends list, has incomplete Unfriend TODO
- `src/pages/FriendRequests.tsx` - Manages received/sent request tabs
- `src/pages/Followers.tsx` - Manages followers list
- `src/pages/Following.tsx` - Manages following list
- `src/pages/BlockedAccounts.tsx` - Manages blocked accounts
- `src/components/social/SocialSkeleton.tsx` - Loading skeleton component
- `src/components/profile/SocialActions.tsx` - Social action buttons (Add Friend, Follow, Block, Unfriend)
- `src/components/profile/PublicProfileHeader.tsx` - Profile header with social actions
- `src/App.tsx` - Routes: `/friends`, `/friend-requests`, `/followers`, `/following`, `/blocked`, `/profiles/:slug`
- `src/components/nav-config.ts` - Sidebar: Social group with Friends, Friend Requests, Followers, Following, Blocked

### API Client (`src/api.ts`)
Existing social methods (all require authentication except public profile reads):
- `createFriendshipRequest(accountId)`
- `getFriendships(params?)`
- `getReceivedFriendRequests(params?)`
- `getSentFriendRequests(params?)`
- `getPendingFriendRequestCount()`
- `acceptFriendshipRequest(id)`
- `declineFriendshipRequest(id)`
- `cancelFriendshipRequest(id)`
- `endFriendship(id)`
- `followAccount(accountId)`
- `getFollowers(params?)`
- `getFollowing(params?)`
- `unfollowAccount(followedAccountId)`
- `silenceFollower(followerAccountId)`
- `unsilenceFollower(followerAccountId)`
- `blockAccount(accountId)`
- `getBlockedAccounts(params?)`
- `unblockAccount(blockedAccountId)`
- `getRelationship(accountId)`
- `publicProfile(slug)`

### Existing Social Pages Test Count
- IDENTITY-277 README reports 29 frontend social tests + 34 pre-existing failures (unrelated areas)

---
## 3. Public Profile Architecture

### Key Files
- `app/models/account_profile.rb`: `VISIBILITIES = %w[public private]`. `as_public_json` serializes only public-safe data.
- `app/controllers/api/v1/public_profiles_controller.rb`: Accessible to anonymous when profile is public. Cache: `public, max-age=60, stale-while-revalidate=30` for anonymous public; `private, no-store` for authenticated/viewer.
- `app/controllers/api/v1/relationships_controller.rb`: `show` returns `private, no-store` with `Vary: Authorization`.

### Visibility Rules
- `AccountProfile#publicly_visible?` → `profile_visibility == "public"`
- `AccountProfile#section_visible?(key, viewer)` → public OR (public + manager(viewer))
- No "friends" visibility level exists in current implementation

---
## 3. Account Search Limitation

### `AccountsController#search` (`app/controllers/api/v1/accounts_controller.rb`)
- Requires authentication
- Restricted to `Current.user.content_manager?`
- Searches `Account.joins(:contact_detail)` — includes unclaimed/roster accounts
- **NOT suitable** for public member discovery — returns staff/roster data

New member discovery endpoint must be separate and scoped to eligible members only.

---
## 4. Confirmed Inconsistencies and Defects

### A. Friends.tsx Unfriend TODO
- **Location:** `src/pages/Friends.tsx:96-97`
- **Issue:** Unfriend button has `// TODO: implement unfriend` — does NOT call `api.endFriendship`
- **Fix needed:** Wire button to `api.endFriendship` with confirmation, error handling, and list refresh

### B. Friends search page-filter only
- **Location:** `src/pages/Friends.tsx:38-40`
- **Issue:** Fetches 20 records and filters the fetched array in React. Cannot find friends on other pages.
- **Fix needed:** For new People discovery, use server-side search. For existing pages, decide whether to implement server-side filtering.

### C. FriendRequests duplicate fetch effects
- **Location:** `src/pages/FriendRequests.tsx:40-46`
- **Issue:** Two `useEffect` hooks triggered by `tab` state can issue duplicate requests on tab changes
- **Fix needed:** Consolidate into one predictable effect/callback

### D. Repeated social list UI patterns
- **Location:** Friends, Followers, Following, Blocked pages
- **Issue:** Loading/error/empty/pagination/card markup repeated across pages
- **Fix needed:** Extract small reusable components/hooks where they improve consistency without excessive abstraction

### E. Profile card DTO mismatch
- **Location:** Throughout codebase
- **Issue:** `FriendshipPayloads#account_summary` is minimal; Public profile uses `AccountProfile` data; Frontend has `AccountSummary`, `PublicProfileData`, `RelationshipState` types
- **Fix needed:** Review whether one compact DTO can serve all use cases

### F. Social tests baseline
- **Location:** IDENTITY-277 README
- **Issue:** Reports 29 frontend social tests and 34 pre-existing failures; needs re-run to distinguish baseline from new work
- **Fix needed:** Re-run current test suite before modifying tests

---
## 5. Deliverables Produced
- `PHASE_00_AUDIT_REPORT.md` (this file)
- Updated implementation plan at repository root: `beachvolleyballhub_people_connections_implementation_plan.md`
- 10 phase-specific documents in `IDENTITY_284_Show connections on homepage/`
- Code consistency analysis identifying 11 required actions

---
## 6. Audit Acceptance Criteria (met)
- [x] Both repositories inspected
- [x] No code modified during audit
- [x] All relevant current implementations documented
- [x] No endpoint/model proposed before audit check for existing equivalent
