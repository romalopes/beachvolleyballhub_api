# PHASE 1 — Product Requirements and UX Specification

**Feature:** Weekly Playing Availability Timetable (BVBH)
**Status:** Complete — built on Phase 0; approved decisions restated as requirements.

## 1. Problem and goals

Group and Organisation members need a shared, timetable-first way to say *when* they might play. Today coordination happens through chats and polls of hand-typed dates. The feature gives every Group and Organisation a weekly grid (days × time slots) where members mark availability, see aggregate demand, and see who else is available — never implying a confirmed game.

Goals: (a) weekly grid is the primary interface; (b) zero-friction multi-slot marking; (c) aggregates + names per slot; (d) optional participant cap enforced by the API; (e) desktop + mobile, day and night themes.

## 2. Personas and user stories

- **Group member (player):** "I open my group's timetable, tick the hours I can play next week, and see who else is in."
- **Organisation member (player):** "My club posts a schedule; I mark availability like any group schedule."
- **Schedule creator (any active member):** "I create a schedule for my group or club, set the slot granularity, and optionally cap how many people can join."
- **Creator/administrator:** "I close the schedule when responses are in, and reopen it if plans change."

Stories: create schedule (owner-scoped, optional cap); navigate weeks; mark/unmark slots; save; view aggregates; inspect slot names; see full state; withdraw; close/reopen (managers); non-members get 404s.

## 3. Functional requirements

1. **Ownership:** exactly one owner — a Group or an Organisation. The creation form lists only Groups/Organisations where the current account is an active member.
2. **Fields:** title (required); optional description; start date/week; slot granularity (`slot_minutes`, default 60); daily window (default 07:00–23:00); optional open/close dates; optional `max_participants` (blank = unlimited).
3. **Timetable:** days as columns (Monday-first), slots as rows; previous/next week; return to current week; date labels include the month on the 1st.
4. **Selection:** tap/click toggles a slot; multi-select; range select where cleanly implementable; unselected ≠ unavailable; own slots visually distinct from aggregate heat; save is one batched request (no per-cell requests) with success/error feedback and no duplicate submissions.
5. **Aggregates:** per-slot count of distinct available members; selecting a slot lists those members' names (membership-visibility permitting).
6. **Capacity (approved rule):** blank cap = unlimited. Participant = account with ≥1 availability record. When full: new participants get a clear API "schedule is full" error and the timetable reads as full (not colour-only); existing participants keep edit/remove; withdrawal of the last record frees a place immediately; racing for the last place cannot overbook — first committer wins, loser sees the error and a refreshed grid. Cap can be raised anytime; lowering below the current participant count is rejected. No bypass: creators/administrators count as participants.
7. **Lifecycle:** `open` (editable) / `closed` (read-only for members, viewable); close/reopen by the creator and by owner/administrators of the owning Group/Organisation (plus curator/admin oversight).
8. **Language:** "Available", "Not marked", "N players available", "x / y participants", "Schedule full". Never "Confirmed", "Booked", "Game scheduled".
9. **Visibility:** Group schedules visible to active Group members (private groups honour `visible_to_user?`); Organisation schedules visible to all active Organisation members; non-members get 404 (hidden-record contract).

## 4. Non-functional requirements

- Weekly endpoint loads only the requested week; no N+1 (grouped SQL counts); no request per cell.
- Authorization entirely server-side; mass-assignment-safe; repeated submissions idempotent.
- Responsive: desktop grid; mobile keeps the grid with horizontal scroll **and** a per-day mode; touch targets ≥ 40px.
- Accessibility: keyboard-togglable cells (`role="grid"`, `aria-selected`), focus rings, accessible names ("Tuesday 12 Aug, 18:00 — available"), updated counts announced, state never colour-only.

## 5. States

Loading; empty (no availability yet, CTA to mark); saving/saved/save-failed; closed (banner, read-only); full (non-participants, with "participants x / y"); lost last-place race (error + refresh); withdrawal confirmation; no permission / no longer a member; no schedules; network error (retry).

## 6. Acceptance criteria (testable)

1. An active Group member sees a "Playing availability" entry on their group and can create a Group schedule; a non-member cannot.
2. An active Organisation member can create an Organisation schedule; all active Organisation members can respond.
3. A schedule with both `group_id` and `organisation_id` (or neither) is impossible (DB constraint).
4. Marking 3 slots saves in one request and renders counts 1→N for all viewers.
5. With `max_participants: 2`, a third distinct member's submission is rejected "schedule is full"; one of the two withdraws; the third can then join.
6. Raising the cap succeeds; lowering below the current count returns 422 with a clear message.
7. Closed schedule: member mutations rejected; view remains.
8. Non-member API access returns 404; cross-owner access (group member → organisation schedule) returns 404.
9. Availability rows key to the member's `account_id`; no PlayerProfile rows are created.
10. DST week renders identically for all members; boundary slots validated.

## 7. Out of scope (unchanged)

Recurring availability; per-slot caps/waitlists; confirmed games/events; Court changes; equipment; payments; attachments; chat; external calendar sync; notification campaigns; accountless-player availability.

## 8. Open items (minor, wording only)

Full-state banner wording; counter placement; mobile day-mode entry.
