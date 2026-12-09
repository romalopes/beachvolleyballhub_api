# Phase 5 — Integrate Training (`/training?view=calendar`)

**Status:** 🗓️ Planned  
**Parent plan:** `../beachvolleyballhub-unified-calendar-plan.md` (§3.3, §7.3, §10 Phase 5)

## Goal

Add tournament events to the Training calendar while preserving training management behaviour.

## Tasks

1. **In `view=calendar`, load tournaments for the displayed month** in addition to existing training sessions. Use `fetchAllTournamentPages` with the same `days` range (half-open overlap) and `publication_state: "active"`.

2. **Use the shared component** (`MonthAgendaCalendar` + adapters), replacing `TrainingCalendarGrid` in calendar mode.

3. **Keep status, mine, series and organisation filters scoped to training sessions** — they must not apply to tournaments.

4. **Provide clear event-type filtering** — same compact selector as Phase 4 (`All events` | `Tournaments` | `Training`), defaulting to `All events`.

5. **Keep training list mode, session detail navigation, create-session controls, templates and series actions intact** — `GroupedWeekList` remains training-only.

6. **Review `range=week` compatibility** — make an explicit decision rather than silently breaking it. If the compact calendar makes week mode unnecessary, handle old `range=week` links gracefully (e.g. fall back to month) and document the final decision here.

7. **Ensure cancelled/private training sessions keep their existing status and visibility rules** (draft/private visibility via `visible_to_user?`, cancelled indicators).

8. **Test both event types and all existing training filters.**

## Repo touchpoints

| File | Action |
|------|--------|
| `beachvolleyballhub/src/pages/Training.tsx` | Add tournament fetch + shared calendar in calendar mode; event-type selector; keep list mode + filters unchanged |
| `beachvolleyballhub/src/components/training/TrainingCalendarGrid.tsx` | Evaluate retirement from default calendar mode (retain only if a true week view survives); remove only after confirming no remaining usages |
| `beachvolleyballhub/src/components/training/TrainingFilterForm.tsx` | No changes expected (training filters stay scoped) |
| `beachvolleyballhub/src/pages/Training.test.tsx` | Update tests for combined calendar + event-type selector |

## Acceptance criteria

- [ ] Calendar mode shows training sessions AND tournaments via shared compact calendar
- [ ] Training filters (status, mine, series, organisation) affect training results only
- [ ] Tournament results use correct time range + all result pages
- [ ] Event-type filtering present and clear
- [ ] Selecting a training row opens `/training/:id`; tournament opens `/tournaments/:slug`
- [ ] Training list mode, templates/series actions, create permissions intact
- [ ] `range=week` compatibility explicitly decided and documented
- [ ] Cancelled/private status + visibility preserved
- [ ] Existing training workflows tested

## Deviations from plan

None anticipated. Tournament filters remain separate and minimal per plan §7.3.

Proceed to Phase 6.
