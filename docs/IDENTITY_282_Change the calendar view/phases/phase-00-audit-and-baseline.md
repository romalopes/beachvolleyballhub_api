# Phase 0 — Audit & Baseline

**Status:** 🗓️ Planned  
**Parent plan:** `../beachvolleyballhub-unified-calendar-plan.md` (§3 Current implementation findings, §10 Phase 0)  
**Date:** 9 December 2026

## Goal

Confirm the current implementation before changing it, and record a verifiable baseline so regressions can be distinguished from pre-existing failures later.

## 1. Routes inspected — all four exist

| Route | File | Current behaviour |
|-------|------|-------------------|
| `/` | `beachvolleyballhub/src/pages/Home.tsx` | Loads training + tournaments together via `api.trainingSessions()` + `fetchAllTournamentPages()`. Supports `showMyTraining`, `showMyTournaments`, 25 km radius, month/week nav, detected/searched location. **Defaults to week view** (`agendaRange = "week"`). |
| `/tournaments` | `beachvolleyballhub/src/pages/Tournaments.tsx` | Calendar and list modes URL-backed; calendar default unless `view=list`. Calendar renders **tournaments only**. Tournament filters, organisation options, relationship filters, month/week nav present. `tournamentsByDay`/`tournamentDayKeys` are timezone-aware. Retrieval via `useTournaments("all", rangeFilters)`. |
| `/training?view=calendar` | `beachvolleyballhub/src/pages/Training.tsx` | Supports `view=list|calendar`. Calendar renders **training sessions only** through `TrainingCalendarGrid`. List mode is `GroupedWeekList`. URL filters: status, mine, training-series, organisation. |
| `/schedule` | `beachvolleyballhub/src/pages/Schedule.tsx` | Chronological list of **training sessions only**. `My schedule only` checkbox sends `mine` to `api.trainingSessions(...)`. **No** monthly calendar grid, no tournament query, no shared calendar toolbar. |


## 2. Shared utilities & API behaviour confirmed

| Utility / API | File | Confirmed semantics |
|---------------|------|---------------------|
| `monthGridDays`, `weekGridDays`, `toISODate` | `src/utils/calendar.ts` | Pure local date math, no timezone shifts. Grid starts on Sunday. |
| `tournamentsByDay`, `tournamentDayKeys`, `tournamentLocalStart` | `src/utils/tournaments.ts` | Timezone-aware (tournament's declared IANA timezone), inclusive at both ends. |
| `fetchAllTournamentPages` | `src/utils/tournaments.ts` | Retrieves all pages (per_page 100); cap enforced by API at 100. |
| `sessionsByDay`, `dayKey` | `src/utils/training.ts` | Local calendar date of session start (browser local). |
| Tournament index | `beachvolleyballhub_api/app/controllers/api/v1/tournaments_controller.rb` | Half-open overlap `[starts_at, ends_at)`; `mine` = participating; paginated (`per_page` ≤ 100). |
| Training sessions index | `beachvolleyballhub_api/app/controllers/api/v1/training_sessions_controller.rb` | Start-date-only `starts_at_from`/`starts_at_to`; `mine` = player's participated sessions; `policy_scope` visibility. |

## 3. Existing components confirmed reusable

- `src/components/calendar/CalendarGrid.tsx` — generic `Item` grid; currently renders full `CalendarEvent` content inside date cells (more than compact markers).
- `src/components/calendar/CalendarEvent.tsx` — compact event surface (icon, eyebrow, title, details); usable for agenda rows.
- `src/components/calendar/CalendarToolbar.tsx` — period navigation + view/range tabs; reusable.
- `src/components/home/UpcomingAgenda.tsx` — already normalises both `TrainingSession` and `Tournament` together; groups tournaments by start date only (not multi-day aware).
- `src/components/training/TrainingCalendarGrid.tsx` — training-only calendar grid.

## 4. Inconsistencies between plan and code (gaps to implement)

The plan §3 findings are **accurate**; no contradictions were found. The following items are "not yet done" as described by the plan, which is exactly the implementation work:


## 5. Baselines recorded (run on `beachvolleyballhub/` main branch)

| Command | Result |
|---------|--------|
| `npm run test` (vitest) | **34 failed / 1336 passed** (9 failed files) — **pre-existing**, matches IDENTITY-277 documentation of unrelated failures. Full log: `/tmp/test-baseline.log` |
| `npm run lint` (eslint) | **55 problems (39 errors, 16 warnings)** — pre-existing. Full log: `/tmp/lint-baseline.log` |
| `npx tsc --noEmit` | **Passes clean** (exit 0). Full log: `/tmp/tsc-baseline.log` |

## 6. Query-string behaviour confirmed

- `/tournaments`: `view`, `range`, `cursor`, `month`, `mine`, `relationship`, `organisation_id`, `organisation_ids`, `scope`, `division_scheme`, `letter_levels`, `division_numbers`, `location`, `temporal_status`, `publication_state`, `starts_at`, `ends_at`, `latitude`, `longitude`, `radius_km`, `page`, `per_page`.
- `/training?view=calendar`: `view`, `range`, `cursor`, `status`, `mine`, `training_series_id`, `organisation`.

## Deliverable

This audit summary plus baseline results. Confirmed file paths, reusable logic, known risks (listed above), and suggested implementation approach (Phase 1 → Phase 7 as numbered in the parent plan §10).

## Exit criteria

- [x] Four routes inspected in source
- [x] API contracts for training + tournaments inspected (overlap, pagination, `mine`, timezone, visibility)
- [x] All imports/usages of `UpcomingAgenda`, `CalendarGrid`, `TrainingCalendarGrid`, `CalendarToolbar` identified
- [x] Query-string behaviour recorded for `/tournaments` and `/training?view=calendar`
- [x] Baseline lint / typecheck / test results recorded separately as pre-existing
- [x] Inconsistencies/gaps between plan and code documented above

Proceed to Phase 1.
| # | Gap | Plan reference | Phase |
|---|-----|---------------|-------|
| 1 | Home defaults to week view; plan targets month default | §3.1, §7.1 | Phase 3 |
| 2 | `CalendarGrid` renders full event cards in cells; plan wants compact markers only | §3.1, §4.4 | Phase 2 |
| 3 | `UpcomingAgenda` does not use `tournamentsByDay`/`tournamentDayKeys` for multi-day tournament marking | §3.1 | Phase 1 |
| 4 | No shared normalised event type / adapters for Tournament + TrainingSession | §6.2 | Phase 1 |
| 5 | No shared `MonthAgendaCalendar` / `CompactMonthGrid` / `EventAgendaList` / `CalendarEventRow` components | §6.1 | Phase 2 |
| 6 | `/tournaments` calendar does not load training sessions | §3.2, §7.2 | Phase 4 |
| 7 | `/training?view=calendar` does not load tournaments | §3.3, §7.3 | Phase 5 |
| 8 | `/schedule` lacks calendar grid, tournament query, shared toolbar | §3.4, §7.4 | Phase 6 |
| 9 | `src/pages/Tournaments.tsx.bak` is a stale backup of the pre-refactor page | — | Phase 7 (cleanup) |
