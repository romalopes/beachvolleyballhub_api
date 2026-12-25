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

## Quick facts

- Backend: `PlayingSchedule`, `PlayingAvailability` models; `PlayingScheduleAvailabilities` service (row-locked, race-safe cap); controllers under `Api::V1`; 39 new tests, all passing.
- Frontend: `PlayingAvailabilityPage` + `playingAvailability` component family; routes `/groups/:orgSlugGroupSlug/availability` and `/organisations/:id/availability`; 11 new tests, suite green (1584).
- The plan that governed this work: `docs/IDENTITY_293_Playing Availability in Groups/beachvolleyballhub_weekly_playing_availability_implementation_plan.md`.
