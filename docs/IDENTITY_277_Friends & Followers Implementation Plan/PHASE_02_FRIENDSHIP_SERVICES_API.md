# Phase 2 — Friendship Services & API (IDENTITY-277)

## 1. Services

### 1.1 `Friendships::CreateRequest`
- Validates: no self, no block, no active relationship, 30-day decline cooldown (cancelled exempt)
- Concurrency-safe: retries once on `RecordNotUnique` (canonical pair unique index)
- Emits `Notifications::WorkflowEvents.friendship_requested` after create

### 1.2 `Friendships::AcceptRequest`
- Only recipient may accept; re-checks blocking under `with_lock`
- Sets status=`accepted`, `responded_at`
- Emits `friendship_accepted` notification (respects silencing)

### 1.3 `Friendships::DeclineRequest`
- Only recipient may decline
- Sets status=`declined`, `responded_at` — starts 30-day cooldown for requester

### 1.4 `Friendships::CancelRequest`
- Only requester may cancel
- Sets status=`cancelled`, `responded_at` — **no cooldown** (per §3.2)

### 1.5 `Friendships::EndFriendship`
- Either friend may end accepted friendship
- Sets status=`ended`, `ended_at` — no cooldown after ending

All services use `InvalidRecord` mixin for consistent error handling.

## 2. Controllers

### 2.1 `FriendshipsController`
| Method | Path | Purpose |
|--------|------|---------|
| POST | `/api/v1/friendships` | Send friend request (`recipient_account_id`) |
| GET | `/api/v1/friendships` | List accepted friendships (paginated) |
| POST | `/api/v1/friendships/:id/accept` | Accept request |
| POST | `/api/v1/friendships/:id/decline` | Decline request |
| POST | `/api/v1/friendships/:id/cancel` | Cancel sent request |
| DELETE | `/api/v1/friendships/:id` | End accepted friendship |

### 2.2 `FriendshipRequestsController`
| Method | Path | Purpose |
|--------|------|---------|
| GET | `/api/v1/friendship_requests/received` | Pending received requests |
| GET | `/api/v1/friendship_requests/sent` | Pending sent requests |

## 3. Pundit Policy (`FriendshipPolicy`)
- `create?` → requester only
- `accept?`/`decline?` → recipient only
- `cancel?` → requester only
- `destroy?` → either friend (accepted only)
- `Scope.resolve` → accepted friendships for current account

## 4. Payload Concern (`FriendshipPayloads`)
`friendship_payload(friendship, viewer:)` returns:
- `id`, `status`, timestamps
- `requester`/`recipient` account summaries (id, slug, display_name, avatar)
- `viewer_is_requester`, `viewer_is_recipient` flags

## 5. Routes
```ruby
resources :friendships, only: %i[create index destroy] do
  member { post :accept; post :decline; post :cancel }
end
get "friendship_requests/received", to: "friendship_requests#received"
get "friendship_requests/sent", to: "friendship_requests#sent"
```

## 6. Tests (29 tests)
- `friendships_controller_test.rb`: 18 tests (create, index, accept, decline, cancel, destroy, auth, blocks, cooldown)
- `friendship_requests_controller_test.rb`: 2 tests (received/sent)
- 5 service tests (create/accept/decline/cancel/end)

## 7. Verification
```bash
bin/rails test test/services/friendships/ test/controllers/api/v1/friendships_controller_test.rb test/controllers/api/v1/friendship_requests_controller_test.rb
# All 29 tests pass
```