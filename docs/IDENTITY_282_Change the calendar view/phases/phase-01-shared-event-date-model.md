# Phase 1 — Shared Event & Date Model

**Status:** 🗓️ Planned  
**Parent plan:** `../beachvolleyballhub-unified-calendar-plan.md` (§6.2 Normalised event representation, §6.3 Date and grouping utilities, §10 Phase 1)

## Goal

Implement and test event normalisation and calendar date logic before the visual rollout. Reuse existing timezone-aware helpers; do not create a competing timezone system.

## Tasks

1. **Define the smallest useful normalised event type** — a discriminated union retaining the original `TrainingSession` or `Tournament` object, with type-prefixed stable IDs so training and tournament IDs cannot collide.

   Illustrative shape (adapt to existing naming):
   ```ts
   type CalendarEventType = "training" | "tournament";

   interface CalendarEventItem {
     id: string;              // `training:123` | `tournament:abc`
     type: CalendarEventType;
     title: string;
     startsAt: string;        // ISO
     endsAt: string;          // ISO
     timeZone?: string | null;
     allDay?: boolean;
     locationLabel?: string | null;
     href: string;            // `/training/:id` or `/tournaments/:slug`
     status?: string | null;
     source: TrainingSession | Tournament;  // retain original for detail rendering
   }
   ```

2. **Add adapters** from existing API types (`TrainingSession`, `Tournament`) to `CalendarEventItem`. Keep event identity stable and type-prefixed.

3. **Reuse existing timezone-aware tournament date helpers** — `tournamentDayKeys`, `tournamentsByDay`, `tournamentLocalStart` from `src/utils/tournaments.ts`. For training sessions, reuse `dayKey`/`sessionsByDay` from `src/utils/training.ts` (local calendar date of start).

4. **Implement pure helpers:**
   - Convert an event to its calendar-local date / date keys.
   - Determine all month-grid dates occupied by an event (multi-day tournaments mark every covered date).
   - Determine whether an event overlaps a selected day / the displayed month.
   - Group month agenda rows by a single display date (multi-day tournament appears **once** in agenda, grouped under its start date; ongoing tournaments spanning into the month show at the beginning of the visible month with an `Ongoing` indication).
   - Sort items deterministically within a day (by start time, deterministic tie-breaker).
   - Return counts/types for calendar markers.

5. **Multi-day tournament rules:**
   - Mark every tournament-local date occupied in the compact grid.
   - Show the tournament once in the month agenda (grouped under start date if inside the month; otherwise at the beginning of the visible month as "Ongoing").
   - Selecting any date covered by a multi-day tournament includes it in that date's filtered agenda.

6. **Add unit tests** (Vitest) for: timezone boundaries, all-day events, multi-day events, events crossing a month boundary, selected-day matching, deterministic ordering, empty days.

## Repo touchpoints

| File | Action |
|------|--------|
| `beachvolleyballhub/src/utils/calendar.ts` | Add pure calendar date helpers if needed (do not modify existing exports) |
| `beachvolleyballhub/src/utils/tournaments.ts` | Reuse `tournamentDayKeys`, `tournamentsByDay` — no changes expected |
| `beachvolleyballhub/src/utils/training.ts` | Reuse `dayKey`, `sessionsByDay` — no changes expected |
| `beachvolleyballhub/src/utils/calendarEvent.ts` *(new)* | Normalised type + adapters + pure helpers |
| `beachvolleyballhub/src/utils/calendarEvent.test.ts` *(new)* | Unit tests for the above |

## Acceptance criteria

- [ ] Multi-day tournament marks all occupied dates in the grid marker map
- [ ] Multi-day tournament appears once in the agenda list
- [ ] Selected-date matching includes any day covered by a multi-day tournament
- [ ] Tournament dates respect the tournament's declared IANA timezone (not browser timezone)
- [ ] All-day, cancelled, private status treatments preserved
- [ ] All unit tests pass; no regressions to existing `calendar.test.ts` / `tournaments.test.ts` / `training.test.ts`

## Deviations from plan

None anticipated — plan §6.2 explicitly allows retaining the original API objects via discriminated unions.

Proceed to Phase 2.
