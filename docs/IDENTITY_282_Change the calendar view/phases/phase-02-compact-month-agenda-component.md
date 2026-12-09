# Phase 2 — Compact Month + Agenda Component

**Status:** 🗓️ Planned  
**Parent plan:** `../beachvolleyballhub-unified-calendar-plan.md` (§4.4 Compact calendar grid, §4.5 Scrollable agenda, §6.1 Suggested component composition, §10 Phase 2)

## Goal

Create the shared visual calendar component in isolation: a compact month grid above a scrollable agenda. No full event titles inside grid cells — only date numbers and small type-aware markers.

## Tasks

1. **Implement `CompactMonthGrid.tsx`** — seven weekday columns (Sunday start, preserving existing convention), conventional month layout. Each cell shows only the date number and small event indicators (dots / restrained markers). Distinguish training vs tournaments without colour alone (small symbols/shapes + accessible labels). Indicate multiple events with a small count or restrained cluster. Distinguish dates outside the current month subtly. Highlight today subtly and the selected date more clearly. Accessible names/labels communicate date + event counts/types. Date cells are keyboard-accessible buttons with `aria-pressed` / `aria-current="date"`.

2. **Implement `EventAgendaList.tsx`** — scrollable agenda directly below the grid. Defined max height with internal scrolling (grid + nav remain visible). Responsive height: viewport-relative max on mobile to avoid tiny nested scroll regions. Group entries by date (each date displayed once). Sort within a day by start time with deterministic tie-breaker. Compact event rows: event type, title, start/end time (or "All day"), location/venue, status/relationship tags. Each row is an accessible link to the existing detail route (`/tournaments/:slug` or `/training/:id`). Loading, error, empty-month, empty-selected-date, partial-error states.

3. **Implement `CalendarEventRow.tsx`** — compact row variant reusing `CalendarEvent` where appropriate, showing type, title, time, location, badges.

4. **Implement `MonthAgendaCalendar.tsx`** — composition of grid + agenda. Manages selected date (component state or optional `date=` URL param — simplest approach), month navigation (Previous / Next / Today), clearing selection on month change, "View all" action. No date selected initially. Agenda shows all matching events for the displayed month.

5. **Reuse/extend `CalendarToolbar.tsx`** — month navigation controls and accessibility approach. Extend only as required for month-only navigation and compact layouts.

6. **Add component tests** — initial unselected state, selecting a date, selecting again to clear, View all, month changes, event type filtering, multi-day events.

7. **Validate responsive behaviour** — mobile, tablet, desktop; high zoom; reduced motion; no hover-revealed info; inner scroll not too short on mobile; no keyboard/touch scroll trapping.

## Repo touchpoints

| File | Action |
|------|--------|
| `beachvolleyballhub/src/components/calendar/CompactMonthGrid.tsx` *(new)* | Compact grid with markers |
| `beachvolleyballhub/src/components/calendar/EventAgendaList.tsx` *(new)* | Scrollable agenda grouped by date |
| `beachvolleyballhub/src/components/calendar/CalendarEventRow.tsx` *(new)* | Compact agenda row |
| `beachvolleyballhub/src/components/calendar/MonthAgendaCalendar.tsx` *(new)* | Grid + agenda composition |
| `beachvolleyballhub/src/components/calendar/CalendarToolbar.tsx` | Reuse/extend for month navigation |
| `beachvolleyballhub/src/components/calendar/MonthAgendaCalendar.test.tsx` *(new)* | Component tests |
| `beachvolleyballhub/src/styles/modules/_calendar.css` *(new or extend)* | Calendar-specific styles (extend existing `_calendar.css` import in PHASE4_SUMMARY if applicable) |

## Acceptance criteria

- [ ] No individual date selected initially; agenda shows all month events
- [ ] Selecting a date filters the agenda; selecting again clears
- [ ] View all clears selection, restores month agenda (does not navigate away)
- [ ] Changing month clears selected date, loads new month's events
- [ ] Today returns to current month without auto-selecting today
- [ ] Event-type controls update both grid markers and agenda rows
- [ ] Grid cells show only dates + small markers, never full event names
- [ ] Agenda rows open correct detail route
- [ ] Component tests pass; mobile + desktop validated

## Deviations from plan

None anticipated. Component names/file splits are suggestions per plan §6.1 — adapt to existing naming.

Proceed to Phase 3.
