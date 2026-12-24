# Phase 0 — Repository discovery and technical design (IDENTITY-291)

**Status:** Complete. No implementation began before this review.

## 1. What was verified in the repositories

Every claim below was read from the actual code before any messaging code was
written.

### Authentication and identity
- `app/controllers/concerns/authentication.rb` — cookie session **or** bearer
  token (`Authorization: Bearer <api_token>`, `Session#api_token` with
  `api_token_expires_at`). `Current.session` → `Current.user` → `Current.user.account`.
- `app/models/current.rb` — `Current.user` is the *effective* (impersonatable) user.
- `app/models/account.rb` — `Account` is the messaging identity; `full_name`
  comes from `contact_detail`; `slug` from `Sluggable`. No separate messaging
  user was introduced.

### Groups, ownership, membership
- `app/models/group.rb` — **no `owner_id` column**. `Group#owner?(user)` reads
  the active owner *membership* (`role: "owner", status: "active"`), so
  ownership transfers are honoured automatically. `owner_membership` renders it.
- `app/models/group_membership.rb` — polymorphic `memberable`
  (Account/PlayerProfile/CoachProfile) plus a convenience `account_id`;
  statuses `pending/active/ended`; `end_membership!` soft-ends. Partial unique
  index guarantees one active owner.

### Social rules
- `app/models/account_block.rb` — `blocked_between?(a, b)` is bidirectional.
- `app/models/friendship.rb` — canonical unordered pair
  (`account_a_id/account_b_id` via LEAST/GREATEST + partial unique index). This
  pattern is reused for conversations.
- Following/friendship is **not** a prerequisite to message (per plan §4.2 the
  simplest safe default was chosen; see decision log).

### Notifications
- `app/models/notification.rb` — `belongs_to :account`, `actor_account`,
  polymorphic `notifiable`; unique `(account_id, event_key)` index is the
  idempotency mechanism.
- `app/services/notifications/publisher.rb` — preference filtering +
  `create_or_find_by!` idempotency + created/seen reporting.
- `app/services/notifications/workflow_events.rb` — domain event rules called
  from controllers/services **after** persistence, never in model callbacks.

### Real-time and jobs
- `config/cable.yml` — `solid_cable` in production (DB-backed, safe across
  processes), `async` in development, `test` in tests.
- `app/channels/application_cable/connection.rb` — cookie-based connection
  auth; **extended** for the SPA (see Phase 5).
- `app/jobs/*` — Solid Queue with `queue_as :background`,
  `retry_on ... wait: :polynomially_longer`, id-only payloads, delivery
  bookkeeping columns (pattern: `ContactMessageDeliveryJob`).

### API conventions
- `config/routes.rb` — `namespace :api { namespace :v1 { ... } }`; nested
  member routes under `resources :groups`.
- No `app/serializers/` — controllers serialize inline or via payload
  concerns (`FriendshipPayloads`, `AccountFollowPayloads` share an
  `account_summary` shape; messaging mirrors it).
- `app/controllers/concerns/pagination.rb` — `paginate(scope)` → `[records, meta]`.
- `app/controllers/api/v1/application_controller.rb` — idempotency-key replay,
  `TestAccess`, `resume_session`.
- Authorization: Pundit (`ApplicationPolicy` denies by default; `authorize`
  calls in e.g. `AnalysesController`) mixed with account-scoped queries
  (e.g. `NotificationsController`), plus 404-not-403 for hidden records.

### Tests
- Minitest + fixtures; `ApiTestHelper#sign_in_with_api_token`, `json_body`;
  `stub_singleton_method` helper (BillingTestHelper) is the app-wide stubbing
  tool; `ActiveJob::TestHelper` is included per test class that asserts
  enqueues. **No mocha** in the bundle.

### Frontend
- Separate React/Vite + TypeScript SPA at `../beachvolleyballhub/`
  (Vercel + Capacitor). Vitest + Playwright. The Rails app's `app/javascript`
  is only Stimulus for the server-rendered UI.

## 2. Design decisions (and their evidence)

| Decision | Rationale |
|----------|-----------|
| Separate `GroupAnnouncement` model (not a Conversation) | Different permissions (owner-only publish), visibility (all members), reply behaviour (none) — plan §6.1 recommendation followed. |
| Canonical pair columns on `conversations` | Mirrors `friendships`; makes duplicate 1:1 conversations a DB constraint, race-safe. Nullable pair leaves room for future group conversations (Phase 7) without a schema change. |
| Soft delete for messages and announcements (`deleted_at`) | Plan §4.5 recommended defaults: no ambiguous global delete; notification history stays explicable. |
| Sender/author always derived from `Current.user.account` | Plan §6.4: never trust client-supplied sender/owner/recipient ids. |
| Notifications published **after** commit; sends wrapped so a notify failure never fails a persisted send | Plan §6.6. |
| Fan-out via background job, recipients re-resolved at delivery | Plan §4.4/§6.6: membership changes between publish and delivery must not notify leavers; idempotent retries via `event_key`. |
| 404 (not 403) for conversations/messages/announcements the caller cannot see | App-wide "hidden record looks like a missing record" contract. |
| Announcements read-gate: active members + curator/admin oversight | Mirrors `GroupsController#require_group_reader!`. |

## 3. Decision log (product-owner defaults applied)

| # | Question | Applied default | Where enforced |
|---|----------|-----------------|----------------|
| 1 | Who can start a conversation? | Any authenticated account with an Account row, subject to block rules | `ConversationPolicy#create?`, `Conversations::Start` |
| 2 | Owner edit/delete announcements? | Edit with `edited_at`; soft-delete (auditable, notification history preserved) | `GroupAnnouncementPolicy`, `GroupAnnouncementsController` |
| 3 | New members see old announcements? | Yes, while currently active members | `GroupAnnouncementPolicy::Scope`, read gate |
| 4 | Access after leaving? | Read access ends (membership-based); no future notifications | Read gate + fan-out re-resolution |
| 5 | Per-member announcement read receipts? | Deferred; announcement unread state comes from the generic notification bell | — |
| 6 | Read receipts visible to sender? | `last_read_at` exposed to the other participant in the conversation payload | `ConversationPayloads` |
| 7 | Moderators publish? | No — owner-only (curator/admin may read, not publish) | `GroupAnnouncementPolicy` |

Open questions requiring owner attention remain listed in §13 of the plan;
none block the shipped scope.

- `app/models/notification_preference.rb` — `event_enabled?(event_type)` gates
  in-app delivery; missing row means defaults.
