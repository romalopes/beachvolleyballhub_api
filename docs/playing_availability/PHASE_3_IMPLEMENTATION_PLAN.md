# PHASE 3 — Implementation Plan and Task Breakdown

**Feature:** Weekly Playing Availability Timetable (BVBH)
**Status:** Complete. Approved decisions (plan §4.3) are treated as fixed inputs; nothing is blocked on product decisions. Only minor presentation wording remains open (Phase 1 §8).

## 1. Execution order and dependencies

```
B1 migration → B2 models → B3 service → B4 controller/routes → B5 tests → F1 api client → F2 components → F3 pages/routes → F4 tests → DOC → QA
```

Backend (API repo) precedes frontend integration; both halves are independently shippable behind their own PRs.

## 2. Backend task list (beachvolleyballhub_api)

| ID | Task | Files | Done when |
| --- | --- | --- | --- |
| B1 | Migration: create `playing_schedules` (FKs to `groups`/`organisations`/`accounts`, status int enum, slot/window/timezone/cap columns) + exactly-one-owner `check_constraint` + cap check + indexes | `db/migrate/…_create_playing_schedules.rb` | `bin/rails db:migrate` succeeds; `schema.rb` updated |
| B2 | Migration: create `playing_availabilities` (FKs, slot identity, unique index on schedule+account+slot_date+starts_at) | `db/migrate/…_create_playing_availabilities.rb` | as above |
| B3 | Models: `PlayingSchedule` (enums, validations incl. exactly-one-owner + window/slot/cap rules, `week_slots_for(date)`, `participants_count`, `full?`, `participated_by?(account)`), `PlayingAvailability` (uniqueness, slot ordering) | `app/models/playing_schedule.rb`, `playing_availability.rb` | unit tests green |
| B4 | Service: `PlayingScheduleAvailabilities` — transactional, `lock!`-based week replace with race-safe cap check (§ PH2-3), clear error classes | `app/services/playing_schedule_availabilities.rb` | concurrency test green |
| B5 | Routes + controllers: nested create/index under `groups`/`organisations`; member show/patch/close/reopen; availability PUT/DELETE. Gates: authentication, eligibility (membership scopes), `visible_to_user?` for private groups, management gate for edit/close/reopen | `config/routes.rb`, `app/controllers/api/v1/playing_schedules_controller.rb`, `group_playing_schedules_controller.rb`, `organisation_playing_schedules_controller.rb` | requests authorise per matrix |
| B6 | Backend tests (Minitest + fixtures): CRUD, ownership constraint, eligibility for both owner types, cap lifecycle incl. concurrency, weekly boundaries, DST, closed schedule, cross-owner 404s, `PlayerProfile` absence | `test/models/playing_schedule_test.rb`, `test/models/playing_availability_test.rb`, `test/controllers/api/v1/playing_schedules_controller_test.rb`, `test/services/playing_schedule_availabilities_test.rb`, fixtures | `bin/rails test` green |
| B7 | Comment updates: extend `Group`/`GroupsController` class comments (playing community, not only selection aid) | same files | comments reflect reality |

## 3. Frontend task list (beachvolleyballhub)

| ID | Task | Files | Done when |
| --- | --- | --- | --- |
| F1 | Typed API functions + interfaces | `src/api.ts` | `tsc -b` clean |
| F2 | Components: `WeeklyTimetableGrid`, `AvailabilityToolbar`, `ScheduleFullBanner`, `SlotParticipantsPopover`, `PlayingScheduleForm` | `src/components/playingAvailability/*` (+ `*.test.tsx`) | grid keyboard-accessible; theme-aware |
| F3 | Page + routes: `PlayingAvailabilityPage` at `/groups/:orgSlugGroupSlug/availability` and `/organisations/:id/availability`; entry points on `GroupDetail`/`OrganisationDetail` | `src/pages/PlayingAvailabilityPage.tsx`, `src/App.tsx`, detail pages | create → grid → save flow works |
| F4 | Frontend tests (Vitest): rendering, nav, selection, aggregates, full state, cap error handling, closed state, permission states, theme | colocated `*.test.tsx` | `npm run test` green |

## 4. Database migration plan

Two additive migrations (B1 → B2), both reversible (`drop_table`), no data backfill, no existing-table changes. Deploy order: migrate → deploy API → deploy SPA. Rollback: redeploy previous SPA/API, then `bin/rails db:rollback STEP=2` (safe: only new tables dropped).

## 5. Test plan summary

- **Unit:** model validations, slot generation (incl. DST weekend), cap validations.
- **Service:** cap race (two concurrent create attempts for the last place — winner + 422 loser), withdrawal frees place, idempotent re-PUT.
- **Controller:** authorization matrix, 404 hidden-record contract, weekly payload shape, closed-schedule mutations rejected.
- **Frontend:** component behaviour + states; Playwright smoke only if the repo's E2E harness covers auth (otherwise documented as manual).

## 6. Documentation tasks

`docs/playing_availability/README.md` + PHASE_4…PHASE_7 docs in the API repo; backend API/domain notes in PHASE_4; frontend notes in PHASE_5; QA evidence in PHASE_6; release notes + deferred list in PHASE_7.

## 7. Risks and mitigations

| Risk | Mitigation |
| --- | --- |
| Cap race under concurrent writes | `lock!` + in-transaction recount; dedicated concurrency test |
| DST edge slots | per-date TZInfo conversion; DST unit tests |
| Private-group leakage | `visible_to_user?` gate + 404 tests |
| Payload size on large weeks | one weekly endpoint; only the requested week; grouped counts |
| Scope creep | out-of-scope list enforced in review (Court, recurring, per-slot caps, booking) |

## 8. Definition of done (per task)

Code follows repo conventions; tests written and passing locally (`bin/rails test` / `npm run test`); no unrelated files touched; phase doc updated with actuals; no unapproved scope.
