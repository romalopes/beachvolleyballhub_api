# Phase 2 — Private messaging frontend (IDENTITY-291)

**Status:** Complete. TypeScript build clean, ESLint clean on new files, 18 new
Vitest tests passing, full SPA suite green (178 files / 1565 tests).

## 1. Screens and routes (`src/App.tsx`)

| Route | Screen | Gate |
|-------|--------|------|
| `/messages` | Inbox | `AuthenticatedRoute` |
| `/messages/:conversationId` | Conversation thread | `AuthenticatedRoute` |

Group announcements are embedded in the existing group screen (see Phase 4).

## 2. API client (`src/api.ts`)

New `Messaging (IDENTITY-291)` section with payload types
(`MessagePayload`, `ConversationPayload`, `ConversationSummary`,
`AnnouncementPayload`) and methods: `getConversations`,
`getConversationUnreadTotal`, `startConversation`, `getConversation`,
`markConversationRead`, `getConversationMessages`, `sendMessage`,
`editMessage`, `deleteMessage`, `getGroupAnnouncements`,
`publishGroupAnnouncement`, `editGroupAnnouncement`,
`deleteGroupAnnouncement`. All reuse the existing `fetchAPI`/`postJSON`
helpers with bearer auth. No shape carries an attachment field.

## 3. Inbox (`src/pages/Messages.tsx`)

- Other participant's avatar (`AuthorizedImage`) and display name, last
  message preview ("You: …" when the caller sent it), last activity time
  (clock time today, date otherwise — shared `src/lib/formatMessageTime.ts`).
- Per-conversation unread badge; "99+" cap; unread rows are visually weightier
  **and** carry an `aria-label` — colour is never the only signal.
- Pagination through the existing `pagination` classes; loading, error
  (`role="alert"`) and empty states.
- Starting a conversation: from a public profile ("Message" affordance can call
  `api.startConversation(accountId)` directly) or any caller of the API; the
  API decides permission and the error is surfaced verbatim (e.g. blocked).

## 4. Conversation (`src/pages/Conversation.tsx` + `src/components/messaging/MessageThread.tsx`)

- Chronological thread, sender distinction by alignment + colour token
  (`--accent-soft`), timestamps, `· edited` marker.
- Text-only composer (textarea, Enter sends / Shift+Enter newlines, 4000-char
  cap mirroring the API) with sending/disabled states.
- Opening the thread marks it read (`markConversationRead`) and refreshes the
  bell/badge via the existing `emitNotificationsChanged` signal.
- Edit (inline form) and soft-delete (confirm dialog) on own messages only;
  deleted messages render a tombstone — the API never serializes their body.
- 404 renders a friendly not-found state with a way back; polling refresh
  (10 s, visibility-gated) keeps the thread current when the socket is
  unavailable — persistence never depends on real-time delivery.

## 5. Navigation

- `nav-config.ts`: "Messages" entry with `MessageCircle` icon in the Social
  group.
- `Sidebar.tsx`: renders `MessagesBadge` (`src/components/MessagesBadge.tsx`)
  for `/messages` — polls `unread_total` every 45 s while visible, refreshes on
  focus, degrades to no badge on any failure (same contract as the bell).
- Mobile bottom nav unchanged (entry discoverable via the sidebar on narrow
  screens; no overcrowding).

## 6. Styling and accessibility

- New styles appended to `src/index.css` under a clearly-marked IDENTITY-291
  block, using only the shared tokens (`--accent`, `--bg-card`,
  `--surface-hover`, `--border-light`, `--text-*`) so day/night themes both
  work without a parallel visual language.
- Keyboard-reachable composer and thread actions; visible focus states via
  `:focus-visible`; semantic `role="list"`/`role="alert"`/`role="status"`
  announcements for failures and publish success; `aria-label`s on icon-only
  buttons; `sr-only` labels on unlabeled inputs.

## 7. Tests (`src/pages/Messages.test.tsx`, `src/components/messaging/MessageThread.test.tsx`)

Cover: inbox listing with unread badge and sender-marked preview; "You:"
prefix; empty state; API error surface; the explicit absence of attachment /
camera / upload controls; own-vs-other message styling; actions only on own
messages; tombstone hiding the body; inline edit flow; delete delegation.

## 8. Explicitly out of scope

No media picker, no camera/gallery, no upload endpoints, no group-chat UI.
