# Playing Availability Timetable — Documentation Index

**Feature:** Weekly Playing Availability Timetable (BVBH, IDENTITY-293)
**Status:** Implemented (Phases 0–7 complete in this working tree; not yet deployed).

## Approved decisions (product owner)

| Decision | Value |
| --- | --- |
| Schedule ownership | Group or Organisation — exactly one owner |
| Group schedule creation | Any active Group member |
| Organisation schedule creation | Any active Organisation member |
| Group schedule participants | All active Group members |
| Organisation schedule participants | All active Organisation members |
| Participant identity | Relationship with `Account` |
| Maximum participants | Configurable when creating a schedule; **enforced by the API** (limit-reached, withdrawal, and concurrent last-place behaviour specified in PHASE_2 §3 / PHASE_4 §2) |

## Documents

1. `PHASE_0_REPOSITORY_DISCOVERY.md` — verified architecture, conventions, eligibility scopes, risks.
2. `PHASE_1_PRODUCT_REQUIREMENTS_AND_UX.md` — requirements, states, acceptance criteria.
3. `PHASE_2_TECHNICAL_ARCHITECTURE.md` — data model, constraints, API contract, timezone strategy, cap design.
4. `PHASE_3_IMPLEMENTATION_PLAN.md` — task breakdown B1–B7 / F1–F4, migration and rollback plan.
5. `PHASE_4_BACKEND_IMPLEMENTATION.md` — delivered backend, enforcement rules, test evidence.
6. `PHASE_5_FRONTEND_IMPLEMENTATION.md` — components, routes, states, deviations and fixes.
7. `PHASE_6_QA_AND_INTEGRATION.md` — executed results, acceptance checklist, defects fixed, performance.
8. `PHASE_7_RELEASE_READINESS.md` — deployment, rollback, manual QA checklist, deferred items.

Post-plan phases (deferred work pulled forward with product-owner approval of the engineering items only):

9. `PHASE_8_TIMETABLE_INTERACTIONS.md` — drag/range selection and the mobile per-day view.
10. `PHASE_9_COPY_PREVIOUS_WEEK.md` — recurring-availability v1 (pattern copy, no stored rule).
11. `PHASE_10_E2E_COVERAGE.md` — mocked-API Playwright journeys; caught and fixed two real frontend defects.
12. `PHASE_11_CODE_SPLITTING.md` — route-level lazy loading; main chunk 3.6 MiB → 807 KiB.

## Quick facts

- Backend: `PlayingSchedule`, `PlayingAvailability` models; `PlayingScheduleAvailabilities` service (row-locked, race-safe cap); controllers under `Api::V1`; 39 new tests, all passing.
- Frontend: `PlayingAvailabilityPage` + `playingAvailability` component family; routes `/groups/:orgSlugGroupSlug/availability` and `/organisations/:id/availability`; 16 playing-availability tests, full suite 1,596 green; drag/range selection, day view, copy-last-week; E2E via `npx playwright test e2e/playing-availability.spec.ts`.
- The plan that governed this work: `docs/IDENTITY_293_Playing Availability in Groups/beachvolleyballhub_weekly_playing_availability_implementation_plan.md`.
