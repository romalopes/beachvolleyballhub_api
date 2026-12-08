# IDENTITY-277: Friends & Followers — Implementation Documentation

**Repository:** beachvolleyballhub_api
**Branch:** main (7135eca)
**Date:** 2026-12-08

---

## Overview

This directory contains the phase-by-phase implementation documentation for the Friends & Followers feature (Issue #277), built on top of the completed Public Profiles feature (IDENTITY-281).

### Feature Summary
- **Mutual friendships** via friend requests (accept/decline/cancel/end)
- **One-way follows** (immediate, independent of friendship)
- **Per-follower silencing** (notification-only, not relationship removal)
- **Account blocking** (mutual effects, transactional cleanup, no restoration on unblock)
- **Social notifications** integrated into existing notification system
- **Viewer-specific relationship state** endpoint for public profiles

---

## Phase Documentation

| Phase | Document | Scope |
|-------|----------|-------|
| 0 | [PHASE_00_AUDIT_AND_TECHNICAL_PROPOSAL.md](PHASE_00_AUDIT_AND_TECHNICAL_PROPOSAL.md) | Repository audit, product decisions, technical architecture |
| 1 | [PHASE_01_DATABASE_AND_MODELS.md](PHASE_01_DATABASE_AND_MODELS.md) | Migrations, models, `SocialGraph` concern, 51 model tests |
| 2 | [PHASE_02_FRIENDSHIP_SERVICES_API.md](PHASE_02_FRIENDSHIP_SERVICES_API.md) | 5 friendship services, 2 controllers, 29 tests |
| 3 | [PHASE_03_FOLLOWS_BLOCKS_API.md](PHASE_03_FOLLOWS_BLOCKS_API.md) | Follows, silencing, blocking services + controllers, 24 tests |
| 4 | [PHASE_04_API_SECURITY_AND_RELATIONSHIP_STATE.md](PHASE_04_API_SECURITY_AND_RELATIONSHIP_STATE.md) | Notifications integration, relationship endpoint, security, 24 tests |

---

## Test Summary

| Category | Tests | Assertions |
|----------|-------|------------|
| Models (Phase 1) | 51 | 137 |
| Services (Phases 2-3) | 37 | 48 |
| Notifications (Phase 3) | 9 | 21 |
| Controllers (Phases 2-4) | 47 | 134 |
| **Total** | **144** | **340** |

All tests pass: `bin/rails test test/models/friendship_test.rb ...`
---

## Key API Endpoints

### Friendships
| Method | Path | Description |
|--------|------|-------------|
| POST | `/api/v1/friendships` | Send friend request |
| GET | `/api/v1/friendships` | List accepted friendships |
| GET | `/api/v1/friendship_requests/received` | Pending received |
| GET | `/api/v1/friendship_requests/sent` | Pending sent |
| POST | `/api/v1/friendships/:id/accept` | Accept request |
| POST | `/api/v1/friendships/:id/decline` | Decline request |
| POST | `/api/v1/friendships/:id/cancel` | Cancel sent request |
| DELETE | `/api/v1/friendships/:id` | End friendship |

### Follows
| Method | Path | Description |
|--------|------|-------------|
| POST | `/api/v1/account/follows` | Follow account |
| DELETE | `/api/v1/account/follows/:id` | Unfollow |
| GET | `/api/v1/account/follows/followers` | List followers |
| GET | `/api/v1/account/follows/following` | List following |
| POST | `/api/v1/account/follows/:id/silence` | Silence follower |
| POST | `/api/v1/account/follows/:id/unsilence` | Unsilence follower |

### Blocks
| Method | Path | Description |
|--------|------|-------------|
| POST | `/api/v1/account/blocks` | Block account |
| GET | `/api/v1/account/blocks` | List blocked |
| DELETE | `/api/v1/account/blocks/:id` | Unblock |

### Relationship State
| Method | Path | Description |
|--------|------|-------------|
| GET | `/api/v1/accounts/:account_id/relationship` | Viewer-specific relationship state |

---

## Product Rules Enforced

| Rule | Implementation |
|------|----------------|
| Friendship = mutual, requires acceptance | `Friendship` status flow: pending → accepted/declined/cancelled |
| 30-day cooldown after decline | `Friendship.request_allowed?` checks `latest_decline_sent_by` |
| Cancel ≠ decline (no cooldown) | `CancelRequest` sets `cancelled` status, not `declined` |
| Following independent of friendship | Separate `account_follows` table; no auto-follow on friendship |
| No remove-follower endpoint | Only unfollow (by follower), silence/block (by followed) |
| Silencing = notification only | `silenced_at` on follow; `Publisher.silence_actor:` for social events |
| Blocking = mutual cleanup | `Accounts::Block` transaction: ends friendship, cancels requests, deletes follows |
| Unblock never restores | `Accounts::Unblock` deletes block row only |
| Social notifications respect silencing | `Publisher.silence_actor:` for `friendship.accepted`, `account.followed` |

---

## Files Created

### Migrations (4)
- `20261208000002_create_friendships.rb`
- `20261208000003_create_account_follows.rb`
- `20261208000004_create_account_blocks.rb`
- `20261208000005_add_canonical_pair_to_friendships.rb`

### Models & Concerns (4)
- `app/models/friendship.rb`
- `app/models/account_follow.rb`
- `app/models/account_block.rb`
- `app/models/concerns/social_graph.rb`

### Services (12)
- `app/services/friendships/{create_request,accept_request,decline_request,cancel_request,end_friendship}.rb`
- `app/services/account_follows/{create,unfollow,silence,unsilence}.rb`
- `app/services/accounts/{block,unblock}.rb`

### Controllers (5)
- `app/controllers/api/v1/friendships_controller.rb`
- `app/controllers/api/v1/friendship_requests_controller.rb`
- `app/controllers/api/v1/account_follows_controller.rb`
- `app/controllers/api/v1/account_blocks_controller.rb`
- `app/controllers/api/v1/relationships_controller.rb`

### Policies (3)
- `app/policies/friendship_policy.rb`
- `app/policies/account_follow_policy.rb`
- `app/policies/account_block_policy.rb`

### Payload Concerns (2)
- `app/controllers/concerns/friendship_payloads.rb`
- `app/controllers/concerns/account_follow_payloads.rb`

### Notifications (2 modified)
- `app/services/notifications/publisher.rb` (silence_actor:, SOCIAL_EVENT_TYPES)
- `app/services/notifications/workflow_events.rb` (friendship_requested, friendship_accepted, account_followed)

### Tests (144 new tests)
- Model: 51 tests
- Service: 37 tests
- Notification: 9 tests
- Controller: 47 tests

---

## Product Decisions Applied

| # | Question | Decision |
|---|----------|----------|
| §12.1 | Profile visibility | Keep public/private + sections; social grants no extra access |
| §12.2 | Friends-visible locations | Not enabled (pending owner sign-off) |
| §12.3 | Pending requests on block | Resolve as `cancelled` + metadata |
| §12.4 | Cooldown after ending friendship | No cooldown |
| §12.5 | Friendship-ended notification | Not sent |
| §12.6 | Relationship state | Separate endpoint (`private, no-store`) |
| §12.7 | Blocking scope | Social graph only |

---

## Next Steps (Frontend - Phase 6)

The API implementation is complete and tested. Frontend implementation (separate repo `beachvolleyballhub`) should:

1. Add API methods to `src/api.ts` (`createFriendshipRequest`, `getFriendships`, `followAccount`, etc.)
2. Extend `PublicProfileHeader.tsx` with friendship/follow controls
3. Build social management pages: Friends, Friend Requests, Followers, Following, Blocked Accounts
4. Add navigation entries in `nav-config.ts` + `Sidebar.tsx`/`MobileBottomNav.tsx`
5. Implement pending request badge
6. Add Vitest tests for new components

---

*Implementation completed 2026-12-08. All 144 API tests passing.*