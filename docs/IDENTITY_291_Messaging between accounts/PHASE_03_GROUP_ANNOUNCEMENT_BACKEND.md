# Phase 3 — Group announcement backend (IDENTITY-291)

**Status:** Complete. All tests listed at the bottom pass.

## 1. Objective

The **current group owner** can publish a text announcement to the group's
members. Stored once against the Group; members read; nobody replies;
notification fan-out is idempotent and membership-aware.

## 2. Ownership verification (re-checked from code before coding)

`Group#owner?(user)` reads the **active owner membership**, not
`created_by_id` (plan §4.3). `GroupAnnouncements::Publish` re-checks
`group.owner_membership&.account_id == author.id` inside the service, so the
rule holds however the service is called, not only through the controller.

## 3. Model

`GroupAnnouncement` — `belongs_to :group`, `author` (Account), `body`
(≤ 4000, validated + DB check), `edited_at`, `deleted_at` (soft delete,
auditable; notification history is never erased). `Group` gained
`has_many :group_announcements, dependent: :destroy`.

## 4. Publishing flow

1. `POST /api/v1/groups/:group_id/announcements` —
   `authorize(@group, :create?, policy_class: GroupAnnouncementPolicy)` →
   owner-only (403 otherwise).
2. `GroupAnnouncements::Publish` — owner + archived-group guards, persists
   once, then **after commit**:
   - `GroupAnnouncementFanoutJob.perform_later(announcement.id)` — id-only
     payload, `queue_as :background`, `retry_on ... polynomially_longer`.
   - `Messaging::Broadcaster.announcement_published` — best-effort socket push.

## 5. Fan-out rules (`GroupAnnouncementFanoutJob`)

- Recipients are **re-resolved at delivery time** from *active* memberships:
  account-keyed rows plus profile-keyed rows whose profile has been claimed by
  an account; deduped by account id; **the author is excluded** (same rule as
  private messages — nobody is notified about their own post).
- Idempotency: `Notifications::Publisher` keys on
  `group:<group_id>:announcement:<announcement_id>`, so retries and duplicate
  enqueues never double-notify.
- Batching: recipients are sliced (500/batch) so large rosters stay cheap.
- A member who left between publish and delivery is never notified; a member
  who joins before delivery is honoured. Read access is live membership-based
  either way.
- Failures are logged **without announcement text** and re-raised for the
  retry policy; the announcement row is committed before the job is enqueued,
  so a failure can never lose content.
- Notification shape: `event_type: "group.announcement"`, title "New
  announcement", message "«Author» posted in «Group».", `target_path:
  /groups/<group_id>`, `notifiable: announcement`.

## 6. API

| Method & path | Behaviour | Authz |
|---------------|-----------|-------|
| `GET /api/v1/groups/:group_id/announcements` | Visible history, newest first, paginated | active member or curator/admin (403 otherwise) |
| `POST /api/v1/groups/:group_id/announcements` | Publish (`{ body }`) → 201 | current owner only |
| `PATCH /api/v1/group_announcements/:id` | Edit (`edited_at` stamped) | author |
| `DELETE /api/v1/group_announcements/:id` | Soft delete | author |

There is deliberately **no reply endpoint**. Announcement ids outside groups
the caller can read resolve to 404 (existence not disclosed).

## 7. Tests (all passing)

`bin/rails test test/models/group_announcement_test.rb
test/policies/group_announcement_policy_test.rb
test/services/group_announcements/publish_test.rb
test/jobs/group_announcement_fanout_job_test.rb
test/controllers/api/v1/group_announcements_controller_test.rb`

Covers: owner-only publish (member and outsider denied via direct API call),
archived-group guard, ownership transfer moves the permission, delivery-time
recipient resolution (leaver never notified, joiner before delivery honoured,
claimed profile deduped, author excluded), retry idempotency, deleted
announcement no-op, member read / outsider 403-404, author-only edit and
soft-delete, enqueue assertion.

## 8. Out of scope (enforced)

No member-to-member group chat, no replies, no attachments, no media controls.
