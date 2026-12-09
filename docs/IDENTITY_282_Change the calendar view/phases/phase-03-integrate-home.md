# Phase 3 — Integrate Home (`/`)

**Status:** 🗓️ Planned  
**Parent plan:** `../beachvolleyballhub-unified-calendar-plan.md` (§3.1, §7.1, §10 Phase 3)

## Goal

Convert the existing combined Home agenda to the new shared compact month-plus-agenda experience, preserving location and personal-event filtering behaviour.

## Tasks

1. **Set the initial range to the current month.** Change `useState<AgendaRange>("week")` → `"month"` in `src/pages/Home.tsx` (line ~182). Verify usability does not regress; if it does, document why.

2. **Replace full event cards inside grid cells with compact indicators.** Evolve `src/components/home/UpcomingAgenda.tsx` to use `MonthAgendaCalendar` instead of `CalendarGrid` + per-cell `CalendarEvent`.

3. **Add the scrollable monthly agenda below** the compact grid.

4. **Preserve location, radius and personal-event filters** — `showMyTournaments`, `showMyTraining`, `LocalEventRadius` ("all" | "25km"), detected/searched location, `agendaRadiusFilter` spread into both queries.

5. **Ensure filter changes update both markers and agenda.**

6. **Verify tournament pagination** (`fetchAllTournamentPages`), location radius behaviour and training date filtering (`starts_at_from`/`starts_at_to`).

7. **Preserve useful links** to `/training?view=calendar` and `/tournaments` (existing `home-agenda-footer` nav), with labels/placement consistent with the new combined display.

8. **Make month navigation and selected-date behaviour independent** from weather/location state (separate concerns in component state).

9. **Use multi-day-aware marker logic** — fix the current gap where `UpcomingAgenda` groups tournaments by start date only; use `tournamentsByDay`/`tournamentDayKeys` for grid markers while keeping agenda single-row-per-tournament.

## Repo touchpoints

| File | Action |
|------|--------|
| `beachvolleyballhub/src/pages/Home.tsx` | Change `agendaRange` default to `"month"`; keep fetch/filter logic |
| `beachvolleyballhub/src/components/home/UpcomingAgenda.tsx` | Evolve internals to use `MonthAgendaCalendar`; add multi-day marker logic; preserve props/API |
| `beachvolleyballhub/src/components/home/UpcomingAgenda.test.tsx` | Update tests for month default + compact grid + agenda |

## Acceptance criteria

- [ ] Home agenda defaults to current month, no date selected
- [ ] Compact grid + scrollable agenda replaces full event cards in cells
- [ ] Both tournaments and training sessions shown
- [ ] `showMyTournaments`, `showMyTraining`, 25 km radius filters affect both markers and agenda
- [ ] Multi-day tournaments mark all covered dates; appear once in agenda
- [ ] Tournament pagination and cancellation behaviour preserved
- [ ] Links to `/training?view=calendar` and `/tournaments` preserved
- [ ] Month navigation/selection independent from weather/location state
- [ ] Home integration tests updated and passing
- [ ] Component remains dashboard-sized, not a full directory

## Deviations from plan

None anticipated — plan §7.1 explicitly calls for evolving `UpcomingAgenda` rather than adding a second Home calendar.

Proceed to Phase 4.
