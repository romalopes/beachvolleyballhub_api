# Phase 4 — Group announcement frontend (IDENTITY-291)

**Status:** Complete. Covered by 6 new Vitest tests; full SPA suite green.

## 1. Placement

`src/components/messaging/GroupAnnouncements.tsx` is embedded in the existing
group screen (`src/pages/GroupDetail.tsx`) between the location and member
sections, following the page's `detail-section` conventions — no new route or
navigation level.

## 2. Owner experience

- The composer renders only when the group's `owner.account_id` matches the
  signed-in account. This is an affordance decision only: the API enforces
  owner-only publishing, and the component surfaces a forbidden response
  verbatim (`role="alert"`) — the UI is never the security boundary.
- Text-only composer (`textarea`, 4000-char cap mirroring the API) with a
  visible "Text only — attachments are not supported." hint, publishing state,
  success state (`role="status"`) and validation/failure states.
- Owner actions per announcement: inline edit (stamps `edited_at` server-side,
  shown as "· edited") and remove (confirm dialog; soft delete — members keep
  the notification they received).

## 3. Member experience

- Announcement history in reverse-chronological order with author avatar,
  display name, publication time and edited state.
- No reply composer, no publish controls, no attachment controls — anywhere in
  the component, including for owners.

## 4. Accessibility and responsiveness

- Semantic sections and lists (`aria-label="Announcements"`, `role="list"`),
  labelled inputs (`sr-only` labels), `aria-label`s on icon-only actions,
  keyboard-reachable composer and row actions, focus-visible states.
- Styles reuse the existing detail-section layout and the shared day/night
  tokens from `index.css`, so mobile and desktop layouts follow the group
  page's responsive behaviour with no separate visual language.

## 5. Tests (`src/components/messaging/GroupAnnouncements.test.tsx`)

Cover: history rendering with author and timestamp; composer hidden from
ordinary members; owner publish flow calling the API with the trimmed body and
showing the success state; the absence of reply and attachment affordances;
verbatim surfacing of a forbidden publish; the edited marker.

`src/pages/GroupDetail.test.tsx` gained a quiet `getGroupAnnouncements` mock so
its roster-focused member tests are not disturbed by the new section (the
section loads empty in those tests).

## 6. Explicitly out of scope

No replies, no member group chat, no media attachments or upload controls.
