# Phase 4 — Integrate Tournaments (`/tournaments`)

**Status:** 🗓️ Planned  
**Parent plan:** `../beachvolleyballhub-unified-calendar-plan.md` (§3.2, §7.2, §10 Phase 4)

## Goal

Add training events to the Tournaments calendar without weakening the tournament directory identity.

## Tasks

1. **In `view=calendar`, load training sessions for the same displayed month/range** as tournament records. Keep tournament retrieval via `useTournaments("all", rangeFilters)`; add `api.trainingSessions({ starts_at_from, starts_at_to, ... })` for the same `days` range.

2. **Combine both event types through the shared normaliser/component** (`MonthAgendaCalendar` from Phase 2 + adapters from Phase 1).

3. **Keep tournament filters scoped to tournaments** — `TournamentFilterForm`, organisation options, relationship filters continue to affect tournament results only. Add only the minimum training-specific filtering needed (or none) — avoid a second large filter panel by default.

4. **Ensure default calendar scope is clear and includes both event types** — add a compact event-type selector (`All events` | `Tournaments` | `Training`), defaulting to `All events` in calendar mode. It controls both grid markers and agenda rows; must not change or erase other filters.

5. **Keep the tournament list mode and tournament detail navigation intact** — `TournamentList` with `groupByWeek` remains tournament-only; do not silently change what `view=list` means.

6. **Preserve URL state and old bookmarked links** — `view`, `range`, `cursor`, `month`, `mine`, `relationship`, organisation filters, etc. Add selected-date URL state only if it can be introduced without breaking the existing contract (validate it belongs to displayed month; clear on month navigation).

7. **Test mixed events, tournament-only and training-only scopes, date selection, month navigation, filters and pagination.**

## Repo touchpoints

| File | Action |
|------|--------|
| `beachvolleyballhub/src/pages/Tournaments.tsx` | Add training fetch + shared calendar in calendar mode; event-type selector; keep list mode unchanged |
| `beachvolleyballhub/src/components/TournamentFilterForm.tsx` | No changes expected (tournament filters stay scoped) |
| `beachvolleyballhub/src/components/TournamentList.tsx` | No changes expected (list mode stays tournament-only) |
| `beachvolleyballhub/src/pages/Tournaments.test.tsx` | Update tests for combined calendar + event-type selector |
| `beachvolleyballhub/src/pages/Tournaments.tsx.bak` | Remove in Phase 7 after confirming no imports |

## Acceptance criteria

- [ ] Calendar mode shows tournaments AND training sessions via shared compact calendar
- [ ] Tournament filters affect tournament results only
- [ ] Event-type selector present, defaults to All events, controls markers + agenda
- [ ] Selecting a tournament row opens `/tournaments/:slug`; training opens `/training/:id`
- [ ] List mode (`view=list`) remains tournament-only
- [ ] Existing URL parameters and bookmarked links preserved
- [ ] Tournament pagination complete (no silent first-page-only)
- [ ] Both event types and existing tournament functionality tested

## Deviations from plan

None anticipated. Training filter additions kept minimal per plan §7.2.

Proceed to Phase 5.
