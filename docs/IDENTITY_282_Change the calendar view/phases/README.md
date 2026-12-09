# Unified Tournament & Training Calendar — Phase Documentation Index

**Parent plan:** `../beachvolleyballhub-unified-calendar-plan.md`  
**Issue:** https://github.com/romalopes/beachvolleyballhub_api/issues/282  
**Repository:** `romalopes/beachvolleyballhub_frontend` (React, TypeScript, Vite) → `beachvolleyballhub/`  
**Related API repository:** `romalopes/beachvolleyballhub_api` (Rails API) → `beachvolleyballhub_api/`

One implementation document per phase. Each records: the exact work, actual repo touchpoints, tests, acceptance criteria, and deviations from the parent plan.

## Phase Status Tracker

| Phase | Title | Status | Doc | Verified |
|-------|-------|--------|-----|----------|
| 00 | Audit & baseline | 🗓️ Planned | [phase-00-audit-and-baseline.md](./phase-00-audit-and-baseline.md) | — |
| 01 | Shared event & date model | 🗓️ Planned | [phase-01-shared-event-date-model.md](./phase-01-shared-event-date-model.md) | — |
| 02 | Compact month + agenda component | 🗓️ Planned | [phase-02-compact-month-agenda-component.md](./phase-02-compact-month-agenda-component.md) | — |
| 03 | Integrate Home (`/`) | 🗓️ Planned | [phase-03-integrate-home.md](./phase-03-integrate-home.md) | — |
| 04 | Integrate Tournaments (`/tournaments`) | 🗓️ Planned | [phase-04-integrate-tournaments.md](./phase-04-integrate-tournaments.md) | — |
| 05 | Integrate Training (`/training?view=calendar`) | 🗓️ Planned | [phase-05-integrate-training.md](./phase-05-integrate-training.md) | — |
| 06 | Integrate Schedule (`/schedule`) | 🗓️ Planned | [phase-06-integrate-schedule.md](./phase-06-integrate-schedule.md) | — |
| 07 | Cross-route QA & cleanup | 🗓️ Planned | [phase-07-cross-route-qa-cleanup.md](./phase-07-cross-route-qa-cleanup.md) | — |

## Global conventions (enforced in every phase)

| Area | Convention | Reference |
|------|------------|-----------|
| Test framework (frontend) | Vitest + React Testing Library — `npm run test` | `beachvolleyballhub/package.json` |
| Lint | ESLint — `npm run lint` | `beachvolleyballhub/package.json` |
| Typecheck / build | `tsc -b && vite build` — `npm run build` | `beachvolleyballhub/package.json` |
| API auth | Bearer token (`bvb_api_token` in frontend localStorage) | `beachvolleyballhub/src/api.ts` |
| Date utilities | `src/utils/calendar.ts` (pure, no timezone shifts); `src/utils/tournaments.ts` (timezone-aware tournament helpers) | `beachvolleyballhub/src/utils/` |
| Pagination | `fetchAllTournamentPages(...)` retrieves all pages (page size 100) | `beachvolleyballhub/src/utils/tournaments.ts` |
| Detail routes | `/tournaments/:slug` and `/training/:id` | plan §4.5 |
| Docs | One `phases/phase-NN-*.md` per phase + `README.md` tracker | this directory |

## Audit baseline (from plan §3 verified against code)

All files referenced in plan §3 exist in `beachvolleyballhub/src`. Verified behaviours (Home week default, full event cards in grid cells, timezone-aware `tournamentsByDay`, tournament-only calendar on `/tournaments`, training-only calendar on `/training`, training-only list on `/schedule`, half-open tournament overlap, start-date-only training range) match the plan. See `phase-00-audit-and-baseline.md` for the complete baseline including pre-existing test/lint failures.
