# Phase 3 — Follows, Silencing & Blocking API (IDENTITY-277)

## 1. Follow Services

### 1.1 `AccountFollows::Create`
- Validates: no self, no block, not already following
- Emits `Notifications::WorkflowEvents.account_followed` (respects silencing)

### 1.2 `AccountFollows::Unfollow`
- Deletes the follow row (follower only via controller)

### 1.3 `AccountFollows::Silence` / `Unsilence`
- Toggles `silenced_at` on the follow row
- Followed account controls silencing of their followers

## 2. Blocking Services

### 2.1 `Accounts::Block` (Transactional)
Creates block row + cleans up in single transaction:
1. Creates `AccountBlock` row (idempotent)
2. Ends accepted friendship → status=`ended`, metadata `{reason: "blocked"}`
3. Cancels pending requests (both directions) → status=`cancelled`, metadata `{reason: "blocked"}`
4. Deletes follows in both directions

### 2.2 `Accounts::Unblock`
- Deletes the block row only
- **Never restores** previous relationships (friendships, follows, pending requests)

## 3. Controllers

### 3.1 `AccountFollowsController`
| Method | Path | Purpose |
|--------|------|---------|
| POST | `/api/v1/account/follows` | Follow account (`followed_account_id`) |
| DELETE | `/api/v1/account/follows/:id` | Unfollow (id = followed_account_id) |
| GET | `/api/v1/account/follows/followers` | List followers (paginated) |
| GET | `/api/v1/account/follows/following` | List following (paginated) |
| POST | `/api/v1/account/follows/:id/silence` | Silence follower (id = follower_account_id) |
| POST | `/api/v1/account/follows/:id/unsilence` | Unsilence follower |

### 3.2 `AccountBlocksController`
| Method | Path | Purpose |
|--------|------|---------|
| POST | `/api/v1/account/blocks` | Block account (`blocked_account_id`) |
| GET | `/api/v1/account/blocks` | List blocked accounts (paginated) |
| DELETE | `/api/v1/account/blocks/:id` | Unblock (id = blocked_account_id) |

## 4. Pundit Policies
- `AccountFollowPolicy`: follower creates, either party destroys, followed silences
- `AccountBlockPolicy`: blocker creates/destroys, index scoped to blocker

## 5. Payload Concern (`AccountFollowPayloads`)
Reuses `account_summary` helper for follower/followed accounts.

## 6. Routes
```ruby
resources :account_follows, path: "account/follows", only: %i[create destroy] do
  collection { get :followers; get :following }
  member { post :silence; post :unsilence }
end
resources :account_blocks, path: "account/blocks", only: %i[create index destroy]
```

## 7. Tests (24 tests)
- Service tests: 9 (follow create/unfollow/silence/unsilence, block/unblock)
- Controller tests: 15 (all endpoints, blocking cleanup, unblock no-restore)

## 8. Key Product Rules Enforced
- ✅ No remove-follower endpoint (only unfollow by follower, silence/block by followed)
- ✅ Blocking cleans up friendships + follows transactionally
- ✅ Unblocking never restores relationships
- ✅ Silencing is per-follower notification switch only (not relationship removal)
- ✅ Cancelled requests from blocking get `metadata: {reason: "blocked"}` for audit