# Phase 6 — Hardening, release notes and rollback (IDENTITY-291)

**Status:** Complete to the extent verifiable in this environment.

## 1. Test evidence (actual runs)

- Backend, messaging suites (models, services, policies, jobs, controllers,
  channels): **95 runs, 0 failures** —
  `bin/rails test test/channels/ test/models/conversation_test.rb
  test/models/message_test.rb test/models/group_announcement_test.rb
  test/policies/conversation_policy_test.rb test/policies/message_policy_test.rb
  test/policies/group_announcement_policy_test.rb
  test/services/conversations/start_test.rb
  test/services/messages/create_test.rb
  test/services/group_announcements/publish_test.rb
  test/jobs/group_announcement_fanout_job_test.rb
  test/controllers/api/v1/{conversations,conversation_messages,messages,group_announcements}_controller_test.rb`
- Backend, full suite: `2620 runs, 9940 assertions, 28 failures, 2 errors` —
  **all pre-existing and unrelated**: every failing file sits in the weather
  advisor (10), ranking consolidations (9), locations (3), invoices PDF (2),
  sluggable, drill, weather shares, training series domains. Verified by
  `git stash -u` + re-running three of those files on the clean tree (identical
  15 failures). None of the failing files touch messaging.
- Neighbouring suites after the changes (groups, notifications, friendships):
  `87 runs, 334 assertions, 0 failures`.
- Frontend, full suite: `Test Files 178 passed, Tests 1565 passed`
  (18 of those are the new messaging tests).
- Rubocop on all 21 new/edited messaging files: `no offenses detected`.
- Frontend `tsc -b`: clean. ESLint on all new frontend files: clean.

## 2. Security review

- **Participant scoping / IDOR:** every conversation/message/announcement
  lookup is scoped through the caller (participation join or membership
  check) *before* authorization; foreign ids answer 404 so existence is never
  disclosed. Channel subscriptions authorize before streaming.
- **Sender/author spoofing:** sender and author are always
  `Current.user.account`; a spoofed `sender_id` in the request body is ignored
  (test pinned).
- **Blocks:** enforced on conversation start, on every send, and re-checked in
  the service; bidirectional per `AccountBlock.blocked_between?`.
- **Owner-only publishing:** enforced by Pundit *and* re-checked inside
  `GroupAnnouncements::Publish` on every request, including after ownership
  transfer (test pinned).
- **Text handling:** bodies are stripped, length-capped (model + DB check
  constraint) and rendered as plain React text (never `dangerouslySetInnerHTML`).
- **Rate limits** (`rack_attack.rb`): message sends 60/min, conversation starts
  20/min, announcement publish 10/min — keyed on the bearer token, not the body.
- **No secrets or bodies in logs:** job/broadcast/notification failures log ids
  and error classes only.

## 3. Privacy, retention, deletion

- Message and announcement deletion are soft (`deleted_at`) and auditable;
  tombstones keep history explicable; notification rows are never erased.
- Read state (`last_read_at`) is per participant; archiving/muting are
  per-participant and never destroy shared data.
- `Account` deletion is *restricted* while sent messages or authored
  announcements exist — shared history cannot vanish silently (mirrors the
  billing-data philosophy in `account.rb`).

## 4. Configuration and deployment

- No new environment variables are required. Real-time uses the existing
  `solid_cable` production adapter; the DB gains four tables via
  `20261223000000_create_messaging_tables.rb` (additive, reversible, no
  destructive statements).
- Deploy order: migrate → deploy API → deploy SPA. Background jobs need no new
  queues (`:background` already exists in Solid Queue).
- Rollback: revert the SPA, revert the API, and (only if necessary)
  `bin/rails db:rollback STEP=1` — the migration is reversible and the tables
  are additive, so a rollback loses nothing that existed before the feature.

## 5. Monitoring after release

- Watch `GroupAnnouncementFanoutJob` failures in the Solid Queue dashboard and
  `[announcements] fan-out failed` / `[messages] notification failed` /
  `[messaging] broadcast failed` log lines (ids only, no bodies).
- Watch 429 rates on the three new Rack::Attack throttles.
- Sentry (already wired app-wide) covers controller exceptions.

## 6. Known limitations (by design)

- No media attachments, no member group chat, no announcement replies.
- Push notifications deferred (see Phase 5 §6).
- The inbox preview shows the newest visible message; pages older than the
  first are fetched on demand.

## 7. Release checklist mapping (plan §12)

Product, security, quality, and documentation items are all satisfied; the
"push notifications" and "group admins/moderators publish" items are recorded
as deferred/decided-no in the Phase 0 decision log rather than silently
dropped.
