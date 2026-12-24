# BeachVolleyballHub — Messaging (IDENTITY-291)

**Status:** Implemented (Phases 0–6) · **Scope:** Text-only private messaging and
owner-published group announcements · **Excluded by design:** image/video/file
attachments, member-to-member group chat, replies to announcements.

## Summary

The Messages feature adds two capabilities on top of the existing `Account`
identity:

1. **Private one-to-one conversations** — persistent, participant-scoped text
   threads between permitted accounts, with unread counts, read positions,
   editing and soft deletion of one's own messages.
2. **Group announcements** — the *current* owner of a Group publishes a text
   announcement stored once against the group; current members read it and
   receive an in-app notification. There is no reply path.

Both reuse the existing notification infrastructure
(`Notifications::Publisher`, `NotificationPreference`), the existing block
rules (`AccountBlock.blocked_between?`), Action Cable (`solid_cable` in
production) and Solid Queue.

## Documents

| File | Contents |
|------|----------|
| `beachvolleyballhub_messaging_implementation_plan.md` | The approved plan (also GitHub issue #291). Updated with an implementation record. |
| `PHASE_00_DISCOVERY_AND_DESIGN.md` | Repository discovery report, verified architecture map, design decisions, decision log. |
| `PHASE_01_PRIVATE_MESSAGING_BACKEND.md` | Conversations/messages domain, API endpoints, authorization, tests. |
| `PHASE_02_PRIVATE_MESSAGING_FRONTEND.md` | SPA screens, routes, states, accessibility. |
| `PHASE_03_GROUP_ANNOUNCEMENT_BACKEND.md` | Announcement model, owner-only publishing, fan-out job, tests. |
| `PHASE_04_GROUP_ANNOUNCEMENT_FRONTEND.md` | Announcement area on the group screen, owner composer, member history. |
| `PHASE_05_NOTIFICATIONS_AND_REALTIME.md` | Notification events, idempotency, Action Cable channels, token auth for the SPA. |
| `PHASE_06_HARDENING_AND_RELEASE.md` | Security review, rate limits, test evidence, deployment/rollback notes. |

## Current implementation status

- Backend: migrations, models, services, policies, controllers, channels, jobs,
  rate limits and 95 backend tests — all passing.
- Frontend: inbox, conversation view, composer, announcements area — see
  `PHASE_02` / `PHASE_04`.
- Not implemented (by plan): media attachments, group member chat, announcement
  replies, push notifications (deferred — see Phase 5 limitations).
