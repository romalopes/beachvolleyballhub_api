# Phase 1 — Messaging domain and private-message backend (IDENTITY-291)

**Status:** Complete. All tests listed at the bottom pass.

## 1. Objective

Secure, persistent one-to-one text messaging: participants only, sender derived
from authentication, duplicate conversations impossible, stable pagination,
per-participant read state. Text-only — no attachment plumbing exists anywhere
in this phase.

## 2. Data model

`db/migrate/20261223000000_create_messaging_tables.rb`

- **conversations** — `last_message_at` (inbox ordering, non-null, DB
  default), canonical pair `account_a_id`/`account_b_id` (nullable), FKs to
  accounts, `account_a_id < account_b_id` check, unique partial index
  `index_conversations_on_canonical_participant_pair` (both ids present).
- **conversation_participants** — FKs to conversations/accounts, unique
  `(conversation_id, account_id)`, `last_read_at`, `archived_at`, `muted_at`,
  index `(account_id, last_read_at)` for inbox arithmetic.
- **messages** — FKs to conversations/accounts (`sender_id`), `body` text
  non-null, `edited_at`, `deleted_at`, index `(conversation_id, created_at)`,
  check `char_length(body) <= 4000`.
- **group_announcements** — (Phase 3) FKs to groups/accounts (`author_id`),
  same body constraints, index `(group_id, created_at)`.

## 3. Models

- `Conversation` — `find_or_create_between!` (race-safe: rescues
  `RecordNotUnique` and re-reads the winner), `participant_for`,
  `includes_participant?`, `other_participant_for`, `mark_read_for!`,
  `ordered_for_inbox`.
- `ConversationParticipant` — uniqueness mirror of the DB index,
  `mark_read!` (never moves backwards), `archive!/unarchive!`.
- `Message` — `visible` / `ordered` / `newest_first` scopes, `as_payload`
  (tombstone for soft-deleted rows: `body: nil, deleted: true`).
- `GroupAnnouncement` — (Phase 3) `visible`/`ordered`, `as_payload`.

`Account` gained `conversation_participants` (destroy), `sent_messages`
(restrict), `authored_group_announcements` (restrict) — shared history must not
vanish with an account, mirroring the billing comment in `account.rb`.

## 4. Services

- `Conversations::Start` — self-guard, recipient-exists guard,
  `AccountBlock.blocked_between?` guard; creates the conversation and both
  participant rows in one transaction; resumable (read state kept).
- `Messages::Create` — participant re-check, block re-check (a block created
  mid-conversation cuts both ways), body strip + validation,
  `last_message_at` stamp, then **after commit**: notification via
  `Notifications::WorkflowEvents.message_created` (failure logged, never fatal)
  and `Messaging::Broadcaster.message_created` (best-effort socket push).

## 5. API

| Method & path | Behaviour | Authz |
|---------------|-----------|-------|
| `GET /api/v1/conversations` | Inbox rows: participants, other participant, last visible message preview, `unread_count`, `last_read_at` | caller's participation only |
| `POST /api/v1/conversations` | `{ recipient_account_id }` → 201 new / 200 resumed | authenticated; block rules in service |
| `GET /api/v1/conversations/:id` | Conversation payload | participant (404 otherwise) |
| `PATCH /api/v1/conversations/:id/mark_read` | Stamps `last_read_at` | participant |
| `GET /api/v1/conversations/:conversation_id/messages` | Newest-first pages incl. tombstones | participant |
| `POST /api/v1/conversations/:conversation_id/messages` | `{ body }` → 201; sender from session | participant; block + length rules |
| `PATCH /api/v1/messages/:id` | Edit own message, stamps `edited_at` | sender (policy); non-participant 404 |
| `DELETE /api/v1/messages/:id` | Soft delete | sender (policy); non-participant 404 |

Payload shapes live in `ConversationPayloads` (`account_summary` matches
`FriendshipPayloads`). Unread count = visible messages from the other side
newer than `last_read_at` (everything, when never read).

## 6. Authorization

- `ConversationPolicy` — participant-only show/update/mark_read/
  send_message/archive; `create?` needs an account; Scope joins participation.
- `MessagePolicy` — read follows participation; update/destroy sender-only.
- Controllers additionally scope every lookup through the caller, so foreign
  ids are 404s and existence is never disclosed.

## 7. Tests (all passing)

`bin/rails test test/models/conversation_test.rb test/models/message_test.rb
test/models/group_announcement_test.rb test/policies/conversation_policy_test.rb
test/policies/message_policy_test.rb test/services/conversations/start_test.rb
test/services/messages/create_test.rb
test/controllers/api/v1/conversations_controller_test.rb
test/controllers/api/v1/conversation_messages_controller_test.rb
test/controllers/api/v1/messages_controller_test.rb`

Covers: canonical pair + uniqueness, idempotency in both argument orders, lost
INSERT race resolution, participant-only read/write, spoof-proof sender,
block rules both directions and mid-conversation, unread arithmetic, tombstone
payloads, notification exactly-once + sender never notified + preference mute
+ failure resilience, outsider 404s, unauthorized 401, empty/oversized body.

## 8. Out of scope (enforced)

No attachments, no ActiveStorage, no upload endpoints, no group chat, no
announcement logic in this phase.
