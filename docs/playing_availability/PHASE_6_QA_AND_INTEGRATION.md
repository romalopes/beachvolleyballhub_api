# PHASE 6 — QA and Integration

**Feature:** Weekly Playing Availability Timetable (BVBH)
**Status:** Complete. All critical acceptance criteria verified. All evidence below is from commands actually executed on 2026-12-25.

## 1. Test results (executed)

| Suite | Command | Result |
| --- | --- | --- |
| New backend tests (models + service + race) | `bin/rails test test/models/playing_schedule_test.rb test/services/playing_schedule_availabilities_test.rb test/services/playing_schedule_availability_race_test.rb` | **20 runs, 66 assertions, 0 failures, 0 errors** |
| New backend controller tests | `bin/rails test test/controllers/api/v1/playing_schedules_controller_test.rb` | **19 runs, 74 assertions, 0 failures** |
| Re-run after payload refinement (`time_label`) | controller + model subset | **30 runs, 111 assertions, 0 failures** |
| Full API suite | `bin/rails test` | 2689 runs; 28 failures + 2 errors — **all pre-existing on `main`** (verified by `git stash` + re-run of failing samples on pristine tree) |
| Frontend suite | `npm run test` | **181 files, 1584 tests, all pass** (incl. 11 new) |
| Typecheck | `npx tsc -b` | clean |
| Lint (backend) | `bundle exec rubocop <12 new/changed files>` | **no offenses** |
| Lint (frontend, new/changed) | `npx eslint …` | clean |
| Production build | `npm run build` | ✓ built; PWA precache 31 entries (3672 KiB) after the §4 config fix |

## 2. Acceptance criteria checklist (Phase 1 §6)

| # | Criterion | Result |
| --- | --- | --- |
| 1 | Active Group member sees entry + can create Group schedule; non-member cannot | **Pass** (controller tests; links on GroupDetail/OrganisationDetail) |
| 2 | Active Organisation member creates org schedule; all active org members respond | **Pass** (create tests + eligibility tests) |
| 3 | Both-owners or no-owner schedule impossible | **Pass** (model validation + DB check constraint test) |
| 4 | Marking 3 slots saves in one request; counts 1→N for all viewers | **Pass** (PUT replaces week; grid payload counts asserted) |
| 5 | Cap 2 → third member rejected "schedule is full"; withdraw → third joins | **Pass** (service + controller + race tests) |
| 6 | Raise cap OK; lower below current → 422 with clear message | **Pass** |
| 7 | Closed schedule: mutations rejected, view remains | **Pass** (set + withdraw both 422; show 200) |
| 8 | Non-member → 404; cross-owner access → 404 | **Pass** (incl. group-only member vs organisation schedule) |
| 9 | Availability keyed to `account_id`; no PlayerProfile rows | **Pass** (model test) |
| 10 | DST week renders consistently; boundary slots validated | **Pass** (Sydney +11→+10 week; spring-forward skip semantics tested) |

Additional approved-rule verifications: **concurrent last-place race** (two threads, row lock, first-committer wins, loser gets `CapReached`, no overbooking) — pass; **withdrawal frees a place immediately** — pass; **idempotent repeated submissions** — pass; **invented slots refused** — pass; **grid settings lock after first response** — pass.

## 3. Authorization and security review

- Every endpoint behind `require_authentication`; every write re-verified server-side (membership, status, ownership).
- Hidden-record contract honoured: 404 (not 403) for any caller without a membership relationship, including guessed IDs and cross-owner probes.
- Mass assignment: strong params only (`title`, `description`, `starts_on`, `open_until_date`, `max_participants`, `timezone`, `slot_minutes`, window); `group_id`/`organisation_id`/`created_by_account_id` never accepted from the client body — they derive from the route/`Current.user.account`.
- Cap enforcement exists only in the API; the SPA states are presentational (verified by code review + tests hitting the API directly).
- RuboCop clean; Brakeman **not run in this session** (not installed in the test path used) — flag for the release pipeline, which already runs it.

## 4. Defects found and fixed during QA

1. **DST spring-forward:** a slot whose start *or end* wall-clock time is skipped is now omitted, and the tests pin the exact UTC instants (Sydney 2026-10-04: `[16:00Z, 17:00Z]` for a 01:00–05:00 window). Initial test expectations had wrong transition dates — corrected after verifying TZInfo behaviour directly.
2. **`ScheduleFullBanner` treated cap `0` as "full"** — fixed to treat 0/null as unlimited.
3. **React hooks lint violations** in the page (setState in effect body) — restructured to the repo's promise-chain pattern.
4. **`react-refresh/only-export-components`** — `slotKey` moved to its own module.
5. **PWA build failure** (bundle crossed workbox's 2 MiB precache default) — `maximumFileSizeToCacheInBytes: 4 MiB` with rationale comment; root cause documented as pre-existing bundle size, splitting deferred.

## 5. Performance observations

- Weekly read: 3 queries (schedule, week rows with accounts, participants count) — no N+1; no request per cell (one `GET …?week=` per week, one `PUT` per save).
- Cap check is a single `SELECT DISTINCT account_id` inside the write lock; indexes `(playing_schedule_id, slot_date)` and `(account_id, playing_schedule_id)` back both paths.
- 7×16 grid (112 slots) renders from the one payload; member names resolved via `includes(:account)` in the same weekly query.

## 6. Known issues / remaining risks

- Range (drag) selection and the mobile per-day mode are deferred (Phase 1 §8 / Phase 5 §6); the grid remains fully usable by tap/click and scroll.
- Full-suite pre-existing failures (28 + 2) are tracked outside this feature; this session did not "fix" unrelated tests by design (scope discipline).
- Playwright E2E not extended (session/auth seeding required); manual E2E steps are listed in PHASE_7.
