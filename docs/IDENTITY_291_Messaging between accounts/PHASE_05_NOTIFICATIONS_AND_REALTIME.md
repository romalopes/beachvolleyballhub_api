# Phase 5 — Notifications and real-time experience (IDENTITY-291)

**Status:** Complete (push notifications documented as a follow-up).

## 1. Notification events

| Event | `event_type` | `event_key` | Recipients | Actor |
|-------|--------------|-------------|------------|-------|
| Private message | `message.received` | `conversation:<id>:message:<message_id>` | the other participant only | sender |
| Group announcement | `group.announcement` | `group:<group_id>:announcement:<announcement_id>` | active members (delivery-time resolution) minus the author | author |

Rules implemented in `Notifications::WorkflowEvents` (called after commit,
never in model callbacks):

- the sender/author is never notified about their own content;
- `NotificationPreference#event_enabled?` gates every recipient (muted event
  types and muted in-app produce no row);
- `Notifications::Publisher` `create_or_find_by!` on
  `(account_id, event_key)` makes replays and job retries exactly-once;
- notification copy is concise and never contains the message body beyond the
  sender's name ("«Name» sent you a message." / "«Author» posted in «Group».");
- unread badges: the existing `GET /api/v1/notifications/unread_count` and the
  SPA bell need no changes — messaging events are ordinary notification rows.

## 2. Resilience contract

- A successfully persisted message/announcement is never lost because push or
  real-time delivery failed: `Messages::Create` wraps its notification call
  (logs `[messages] notification failed for message=<id>` — no body) and
  `Messaging::Broadcaster` wraps every socket broadcast.
- `GroupAnnouncementFanoutJob` retries 3× with polynomial backoff; the
  announcement is committed before enqueue; recipients re-resolve each run.
- Message bodies and announcement bodies are never logged.

## 3. Real-time transport

Production uses **`solid_cable`** (database-backed, safe across processes and
instances — verified in `config/cable.yml`). Development is `async`, tests are
`test`. Persistence does not depend on the socket: every screen falls back to
normal API refresh.

### Channels

- `ConversationChannel` — `subscribe(conversation_id:)`; authorized by
  participation; streams `conversation:<id>`.
- `GroupAnnouncementChannel` — `subscribe(group_id:)`; authorized by active
  membership or curator/admin oversight; streams `group:<id>:announcements`.
- `reject and return` on any failure — a rejected subscription must never
  reach `stream_from`.
- Broadcast payloads reuse the API shapes (`message.as_payload`,
  `announcement.as_payload`) with an `event:` discriminator
  (`message.created`, `message.updated`, `announcement.created/updated/removed`).

### Connection auth for the SPA

`ApplicationCable::Connection` now accepts the SPA's API bearer token as a
`token` query param (the SPA is cross-origin; cookies do not ride WebSockets
reliably). It resolves the same `Session` row as the JSON API, including the
`api_token_expires_at` check. The token is never logged.

## 4. Reconnect and fallback

- The SPA's socket handling treats a closed/failed socket as a signal to
  refetch (see `PHASE_02`/`PHASE_04`); no message or announcement is shown
  from the socket alone without the API list being authoritative.
- No in-memory pub/sub is used in production; `solid_cable` persists across
  processes.

## 5. Tests (all passing)

`bin/rails test test/channels/conversation_channel_test.rb
test/channels/group_announcement_channel_test.rb`

Covers: participant subscribes and streams; non-participant, unknown id and
unauthenticated connections rejected; member streams the group; non-member and
unknown group rejected. Notification behaviour (exactly-once, sender exclusion,
preference muting, failure resilience) is covered in the Phase 1/Phase 3
suites; fan-out idempotency in the Phase 3 job suite.

## 6. Follow-ups (documented, not implemented)

- Push notifications (PWA service worker / Capacitor
  `@capacitor/push-notifications`): the frontend already ships the Capacitor
  plugin; a delivery channel can be added to `Notification` (the `emailed_at`
  pattern shows the intended extension point) without touching this feature's
  domain.
- Announcement per-member read receipts: deferred per decision log.
