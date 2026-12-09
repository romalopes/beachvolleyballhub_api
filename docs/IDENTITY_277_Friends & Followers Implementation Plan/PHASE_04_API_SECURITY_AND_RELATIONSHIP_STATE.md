# Phase 4 — API Security & Relationship State (IDENTITY-277)

## 1. Notifications Integration (Phase 3 recap)

### 1.1 `Notifications::Publisher` Extensions
- Added `silence_actor:` keyword argument (default `false`)
- Added `SOCIAL_EVENT_TYPES = %w[friendship.request friendship.accepted account.followed]`
- When `silence_actor: true` AND event is social type AND recipient has silenced actor → notification suppressed
- Non-social events (training, membership, analysis, etc.) **never** affected by silencing
- Preference muting (`muted_event_types`) still applies independently

### 1.2 `Notifications::WorkflowEvents` Social Events
| Method | Event Type | Actor | Silence? | Purpose |
|--------|------------|-------|----------|---------|
| `friendship_requested(friendship)` | `friendship.request` | requester | `false` (always notify) | New friend request |
| `friendship_accepted(friendship)` | `friendship.accepted` | recipient | `true` | Request accepted |
| `account_followed(follow)` | `account.followed` | follower | `true` | New follower |

Called from services **after** transaction commits.

### 1.3 Notification Tests
- `publisher_silence_test.rb`: 6 tests (silencing, non-social events, explicit opt-in, no actor, preference muting)
- `workflow_events_social_test.rb`: 3 tests (request, accepted with silencing, followed with silencing)

## 2. Relationship State Endpoint

### 2.1 `GET /api/v1/accounts/:account_id/relationship`
Returns viewer-specific relationship data for public profile header:

```json
{
  "relationship": {
    "is_following": true,
    "is_followed_by": false,
    "is_friend": false,
    "friendship_status": "pending",
    "pending_friendship": { "id": 123, "direction": "sent" },
    "is_blocked": false,
    "has_blocked_viewer": false,
    "can_send_friend_request": true,
    "friendship_cooldown_until": "2026-12-15T10:00:00Z"
  }
}
```

**Cache headers:** `Cache-Control: private, no-store` + `Vary: Authorization`
- Prevents cross-account cache pollution (public profile uses `public, max-age=60` for anonymous)
- Anonymous visitors get 401 (requires authentication)

### 2.2 Implementation (`RelationshipsController`)
- Uses `SocialGraph` concern methods: `following?`, `followed_by?`, `friend_of?`, `blocked?`, `blocked_by?`, `can_request_friendship_with?`
- `friendship_cooldown_until` returns nil when cooldown expired
- `pending_friendship` includes direction (`sent`/`received`)

## 3. Security & Authorization

### 3.1 IDOR Protection
- All controllers scope to `current_account` via `policy_scope` or explicit `current_account.association.find_by!`
- 404 on foreign records (no 403 info leak)
- `require_authentication` on all mutating endpoints

### 3.2 Blocking Enforcement
- `AccountBlock.blocked_between?` checked in:
  - `Friendships::CreateRequest` / `AcceptRequest`
  - `AccountFollows::Create`
  - `Accounts::Block` (idempotent)
  - `can_follow?` / `can_request_friendship_with?` / `can_accept_friendship?` (SocialGraph)

### 3.3 Pagination
All list endpoints use `Pagination` concern → `{ data: [...], meta: { page, per_page, total, total_pages } }`

## 4. Tests (15 controller tests + 9 notification tests = 24 tests)

### 4.1 `RelationshipsControllerTest` (10 tests)
- No connection, following, followed_by, friends, pending (sent/received)
- Blocked (is_blocked / has_blocked_viewer)
- Cooldown (active / expired)
- Cache headers verification

### 4.2 Security Tests (in controller tests)
- Auth required (401)
- Foreign record → 404
- Blocked pair cannot follow/request
- Unauthorized access to silence/unsilence/destroy → 404

## 5. Verification
```bash
bin/rails test test/controllers/api/v1/relationships_controller_test.rb test/services/notifications/
# All 24 tests pass (plus 2 friendship_requests#count tests = 26 controller/notification tests)
```