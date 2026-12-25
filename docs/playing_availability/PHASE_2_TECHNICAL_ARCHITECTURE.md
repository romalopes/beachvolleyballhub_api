# PHASE 2 — Technical Architecture and Data Model

**Feature:** Weekly Playing Availability Timetable (BVBH)
**Status:** Complete — implements the approved decisions using Phase 0 conventions.

## 1. Architecture overview

Rails owns everything: models + validations + constraints, a service object for the race-safe availability write, namespaced API controllers with membership/visibility gates, and JSON payloads built in controllers. The SPA consumes one weekly endpoint per schedule and renders a new weekly-hours-grid component family. No background jobs; all writes synchronous.

## 2. Data model

```mermaid
erDiagram
    GROUP ||--o{ PLAYING_SCHEDULE : owns
    ORGANISATION ||--o{ PLAYING_SCHEDULE : owns
    ACCOUNT ||--o{ PLAYING_SCHEDULE : creates
    PLAYING_SCHEDULE ||--o{ PLAYING_AVAILABILITY : has
    ACCOUNT ||--o{ PLAYING_AVAILABILITY : marks
```

**`playing_schedules`** — `group_id` (nullable FK), `organisation_id` (nullable FK), `created_by_id` (FK → accounts, required), `title` (string, required), `description` (text), `status` (integer enum: `open` 0 / `closed` 1, default open), `slot_minutes` (integer, default 60), `window_starts_at` + `window_ends_at` (time-of-day, default 07:00/23:00), `starts_on` (date, required — first week's Monday), `open_until_date` (date, nullable), `max_participants` (integer, nullable — blank = unlimited), `timezone` (string, required, IANA; validated against TZInfo identifiers), timestamps.

**`playing_availabilities`** — `playing_schedule_id` (FK, required), `account_id` (FK, required), `slot_date` (date), `starts_at` (datetime), `ends_at` (datetime), timestamps. No `PlayerProfile` reference anywhere (Account decision).

### Constraints and indexes

- **Exactly one owner:** model validation + `check_constraint` requiring exactly one of `group_id` / `organisation_id` non-null.
- **Cap validity:** `check_constraint "max_participants IS NULL OR max_participants > 0"`.
- **Uniqueness:** unique index `(playing_schedule_id, account_id, slot_date, starts_at)` — one row per account per slot; re-submitting is idempotent.
- **Performance indexes:** `(group_id)`, `(organisation_id)`, `(playing_schedule_id, slot_date)`, `(account_id)`.
- **DST-safe slot identity:** a slot is `(slot_date, starts_at)` in **UTC**, derived once from (schedule timezone, local date, local time); slots are never stored as local wall time alone.

## 3. Participant capacity (API-enforced, race-safe)

The availability write path runs inside `PlayingSchedule.transaction`:

1. `schedule = PlayingSchedule.lock!` — the row lock serialises writers on one schedule.
2. Recount distinct participating accounts (`DISTINCT account_id`) inside the transaction.
3. Submitter already a participant → allow (edit/remove unaffected).
4. Full and submitter is new → raise → 422 `{ errors: ["Schedule is full (x / y participants)"] }`.
5. Otherwise insert/keep the slots; commit releases the lock. First committer wins the last place; the loser's transaction rechecks after acquiring the lock and sees the updated count — no overbooking is possible.
6. Withdrawal (removing the submitter's last availability) frees a place immediately; the next writer's recount sees it.
7. Cap edits: raise anytime; lowering to ≥ the current count allowed; below → validation error `max_participants "cannot be lower than the number of current participants (x)"`.

## 4. Eligibility and authorization matrix

Eligibility: `GroupMembership.active.for_user_subjects(user)` on the owning group; `OrganisationMembership.active.for_user_subjects(user)` on the owning organisation. The controller resolves the schedule owner first (`group_id` XOR `organisation_id`), then applies the owner's rule. Private groups additionally require `Group#visible_to_user?`.

| Action | Creator | Active member (owner) | Owner/admin of owner | Curator/admin | Non-member |
| --- | --- | --- | --- | --- | --- |
| View schedule/week | Yes | Yes | Yes | Yes | 404 |
| Create schedule | n/a | Yes (in own Group/Org) | Yes | Yes | 404/403 |
| Set/remove own availability | Yes | Yes (unless full & not participant) | Yes | Yes | 404 |
| Edit metadata / cap / close-reopen | Yes | No | Yes | Yes | 403 |

## 5. API contract (all under `/api/v1`, bearer auth)

| Endpoint | Purpose |
| --- | --- |
| `GET /groups/:group_id/playing_schedules` | List the group's schedules (metadata incl. `can_edit`, `participants_count`, `max_participants`) |
| `GET /organisations/:organisation_id/playing_schedules` | Same for an organisation |
| `POST /groups/:group_id/playing_schedules` · `POST /organisations/:organisation_id/playing_schedules` | Create (creator = `Current.user.account`) |
| `GET /playing_schedules/:id?week=2026-01-05` | Detail + that week's grid: `slots: [{slot_date, starts_at, ends_at, count, available: [{account_id, name}], mine}]`, `participant_count`, `is_participant`, `is_full`, `timezone`, `status` |
| `PATCH /playing_schedules/:id` | Metadata/cap edits (cap rules per §3) |
| `POST /playing_schedules/:id/close` · `POST /playing_schedules/:id/reopen` | Lifecycle |
| `PUT /playing_schedules/:id/availability` | `{ slots: [{slot_date, starts_at, ends_at}] }` — replaces the caller's availability for that week inside the cap-safe transaction; idempotent |
| `DELETE /playing_schedules/:id/availability?week=…` | Withdraw the caller's availability for that week |

Errors: 404 unknown/not-visible; 403 wrong role; 422 validation/cap/full/lowered-cap. `week` is a Monday date; the server derives the week's slots from the schedule's timezone and window settings — the client never computes slot times.

## 6. Timezone strategy

Store `starts_at`/`ends_at` as UTC instants plus `slot_date` as the schedule-local calendar day. The weekly grid is derived by iterating the requested week's 7 local dates in `schedule.timezone`, materialising each slot's local start/end, and converting to UTC for storage/lookup — DST shifts are handled by TZInfo per date (a 23h/25h day yields fewer/more distinct UTC instants but the same local slots). The SPA renders slot labels sent by the API and never re-derives times client-side.

## 7. Frontend data flow

`src/api.ts` gains typed functions (`fetchPlayingSchedules`, `createPlayingSchedule`, `fetchPlayingScheduleWeek`, `updatePlayingSchedule`, `putPlayingScheduleAvailability`, `deletePlayingScheduleAvailability`, close/reopen) and TS interfaces. New `src/components/playingAvailability/` family: `WeeklyTimetableGrid` (days × slots, keyboard grid), `AvailabilityToolbar` (week nav, save state), `ScheduleFullBanner`, `SlotParticipantsPopover`, `PlayingScheduleForm` (owner select, cap field). `GroupDetail.tsx` and `OrganisationDetail.tsx` get a "Playing availability" section; routes `/groups/:orgSlugGroupSlug/availability` and `/organisations/:id/availability` render `PlayingAvailabilityPage` inside `AuthenticatedRoute`. State is local (`useState`/`useReducer`) — no new global store.

## 8. Migration, rollback, alternatives

- **Migration 1:** create `playing_schedules`. **Migration 2:** create `playing_availabilities`. Independent, additive; rollback = `drop_table` in reverse order; nothing pre-existing is touched.
- **Alternatives considered:** (a) polymorphic owner — rejected (no precedent for owned content; FK+constraint is the repo pattern); (b) separate `PlayingScheduleSlot` rows — rejected: slots are derived from schedule settings and interval rows already support uniqueness and aggregation; (c) counter cache for participants — rejected: a locked recount inside the transaction is simpler and race-correct.

## 9. Exit criteria

Data model consistent; API contract documented; timezone strategy explicit; cap enforcement explicit and race-safe; authorization matrix defined; sequencing of the build delegated to Phase 3.

