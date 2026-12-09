# Phase 7 — Cross-Route QA & Cleanup

**Status:** 🗓️ Planned  
**Parent plan:** `../beachvolleyballhub-unified-calendar-plan.md` (§10 Phase 7, §11 Test matrix and acceptance criteria, §13 Final implementation report)

## Goal

Ensure all four calendar surfaces behave consistently and the implementation is maintainable.

## Tasks

1. **Compare the four routes side by side** (`/`, `/tournaments`, `/training?view=calendar`, `/schedule`) for consistent month navigation, markers, selected date, agenda grouping, row details and scrolling.

2. **Test all four routes** at mobile, tablet and desktop sizes.

3. **Test month changes, current day, month boundaries, DST/timezone edge cases and multi-day tournaments.**

4. **Test empty states, one-resource failure, both-resource failure, slow requests and rapid filter/month changes.**

5. **Test signed-in and guest states** and resource privacy/visibility.

6. **Verify existing query parameters and bookmarked URLs** still work on all four routes.

7. **Run relevant unit, component and integration tests, lint, TypeScript build and production build.** Fix regressions caused by this work; distinguish pre-existing failures (baseline: 34 test failures / 9 files, 55 lint problems — see `phase-00-audit-and-baseline.md`).

8. **Remove unused components/helpers only after confirming there are no remaining usages:**
   - `src/pages/Tournaments.tsx.bak` — stale backup of the pre-refactor page; remove.
   - `src/components/training/TrainingCalendarGrid.tsx` — remove only if week mode was retired and no imports remain.
   - Any dead `CalendarGrid`/`CalendarEvent` usages replaced by the shared component.
   - Do not leave obsolete calendar implementations in active use just because a replacement has been added.

9. **Update developer documentation** — this directory's `README.md` status tracker, plus any relevant repo docs.

## Test matrix (from plan §11)

### Core calendar behaviour
- [ ] Opens on current month (or valid URL-encoded month)
- [ ] No date selected initially
- [ ] No selection → agenda shows all matching tournaments + training for month
- [ ] Agenda grouped by date, sorted chronologically
- [ ] Bounded usable scroll area; calendar visible while agenda scrolls
- [ ] Selecting date filters agenda; selecting again clears
- [ ] View all restores month agenda
- [ ] Month change clears selection, loads new month
- [ ] Today returns to current month without auto-selecting today
- [ ] Event-type controls update markers AND agenda rows

### Event correctness
- [ ] Types distinguishable without colour alone
- [ ] Each event opens correct detail route
- [ ] Tournament dates respect declared timezone
- [ ] Multi-day tournaments mark every occupied date
- [ ] Multi-day tournaments appear once in agenda (not once per day)
- [ ] Tournament overlapping selected month not omitted (began previous month)
- [ ] Any date covered by multi-day tournament includes it in agenda
- [ ] All-day, cancelled, private status treatments preserved
- [ ] Tournament pagination complete

### Route-specific behaviour
- [ ] Home retains location search/detection, 25 km radius, personal-event filters
- [ ] Tournaments retains filter form, organisation options, relationship semantics, tournament-only list mode
- [ ] Training retains status/mine/series/organisation filters, training-only list mode, templates, series, create permissions
- [ ] Schedule includes both types; personal filter applies to participation in both
- [ ] Existing links and query-string contracts continue to work (or documented migration)

### Quality
- [ ] No new DB migration or API endpoint unless a demonstrated gap requires it
- [ ] Loading, empty, selected-date-empty, error, partial-error states clear
- [ ] Rapid navigation/filter changes show no stale results
- [ ] Keyboard + screen-reader users can navigate dates and rows
- [ ] Compact grid + agenda work on mobile, tablet, desktop
- [ ] Lint, TypeScript, relevant tests, production build pass (pre-existing failures identified separately)

## Final implementation report (per plan §13)

At completion, this phase doc must be updated to include:
- Summary of final shared calendar architecture
- Route-by-route description of what changed
- Files created, changed and removed
- Any API/backend changes and why unavoidable (ideally none)
- How tournament timezone + multi-day events are handled
- How filters and personal-schedule semantics work per page
- How URL state/backward compatibility was preserved
- Test, lint, typecheck and build results
- Any deviations from the plan and reasons
- Any remaining known limitations or follow-up work
