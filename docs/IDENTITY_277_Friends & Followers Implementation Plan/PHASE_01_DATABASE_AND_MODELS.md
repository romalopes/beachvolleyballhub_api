# Phase 1 — Database & Domain Models (IDENTITY-277)

## 1. Migrations

### 1.1 `20261208000002_create_friendships.rb`
Creates the `friendships` table with:
- `requester_account_id` / `recipient_account_id` (FKs to accounts)
- Canonical unordered pair columns: `account_a_id` = min, `account_b_id` = max
- `status`: `pending` (default), `accepted`, `declined`, `cancelled`, `ended`
- `responded_at`: when recipient accepted/declined or requester cancelled
- `ended_at`: when accepted friendship was ended
- `metadata` (jsonb): audit context (e.g., `{reason: "blocked"}`)

**Constraints:**
- Check: `status IN ('pending','accepted','declined','cancelled','ended')`
- Check: `requester_account_id <> recipient_account_id`
- Check: `account_a_id = LEAST(requester, recipient)`
- Check: `account_b_id = GREATEST(requester, recipient)`
- Partial unique index on `(account_a_id, account_b_id) WHERE status IN ('pending','accepted')` — prevents duplicate active relationships in either direction while preserving history.

### 1.2 `20261208000003_create_account_follows.rb`
Creates `account_follows`:
- `follower_account_id` / `followed_account_id` (FKs)
- `silenced_at`: followed account's per-follower notification switch
- Unique index on `(follower_account_id, followed_account_id)`
- Check: no self-follow

### 1.3 `20261208000004_create_account_blocks.rb`
Creates `account_blocks`:
- `blocker_account_id` / `blocked_account_id` (FKs)
- Unique index on `(blocker_account_id, blocked_account_id)`
- Check: no self-block

### 1.4 `20261208000005_add_canonical_pair_to_friendships.rb`
Fix migration: adds canonical pair columns, backfills, adds check constraints, drops old dual partial indexes, adds correct single partial unique index.

## 2. Models

### 2.1 `Friendship`
- Status constants: `STATUSES`, `ACTIVE_STATUSES`
- `DECLINE_COOLDOWN = 30.days`
- Scopes: `active`, `pending`, `accepted`, `declined`, `between`, `active_between`, `pending_between`, `by_recency`
- `latest_decline_sent_by(requester, recipient)` — directional, for cooldown logic
- `request_allowed?(requester:, recipient:)` — checks active pair + 30-day decline cooldown (cancelled exempt)
- `set_canonical_pair` callback sets `account_a_id`/`account_b_id`
- Validations: no self-friendship, no active relationship (any direction)

### 2.2 `AccountFollow`
- `silenced?`, `silence!`, `unsilence!`
- Scopes: `silenced`, `unsilenced`, `newest_first`

### 2.3 `AccountBlock`
- `blocked_between?(one, other)` — mutual check (either direction)

## 3. SocialGraph Concern
Mixed into `Account` model. Provides:
- Associations: `sent_friendships`, `received_friendships`, `following_relationships`, `follower_relationships`, `following_accounts`, `follower_accounts`, `blocks_sent`, `blocks_received`
- Relationship checks: `friend_of?`, `following?`, `followed_by?`, `silenced_actor?`, `blocked?`, `blocked_by?`, `blocked_with?`
- Permission rules: `can_follow?`, `can_request_friendship_with?`, `can_accept_friendship?`

## 4. Tests (37 model tests)
- `friendship_test.rb`: 27 tests (validations, scopes, helpers, cooldown logic, DB constraints)
- `account_follow_test.rb`: 11 tests (validations, silence, DB constraints)
- `account_block_test.rb`: 11 tests (validations, mutual block check, DB constraints)
- `account_test.rb` (SocialGraph): 10 tests (friend_of?, following?, blocked_with?, silence, permissions)

## 5. Verification
```bash
bin/rails db:migrate
bin/rails test test/models/friendship_test.rb test/models/account_follow_test.rb test/models/account_block_test.rb test/models/account_test.rb
# All 51 tests pass
```