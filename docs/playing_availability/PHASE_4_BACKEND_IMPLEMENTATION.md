# PHASE 4 — Backend Implementation

**Feature:** Weekly Playing Availability Timetable (BVBH)
**Status:** Complete. All new tests pass; the full suite's 28 pre-existing failures were verified (via `git stash`) to exist on clean `main` and are unrelated to this feature.

## 1. Delivered (task IDs from Phase 3)

- **B1** `db/migrate/20261226000000_create_playing_schedules.rb` — FKs to groups/organisations/accounts; `status` (`open`/`closed`) with check constraint; slot/window/timezone/cap columns; **exactly-one-owner check constraint**; positive-cap and slot checks.
- **B2** `db/migrate/20261226000100_create_playing_availabilities.rb` — FKs; `slot_date` + `timestamptz starts_at/ends_at`; unique index `(schedule, account, slot_date, starts_at)`; weekly-range and per-account indexes.
- **B3** `app/models/playing_schedule.rb` (exactly-one-owner, recognisable IANA timezone, window ordering, cap-not-below-participants; DST-aware `week_slots`/`week_slot_keys`; `participants_count`, `full?`, `participated_by?`, `slot_settings_locked?`) and `app/models/playing_availability.rb` (uniqueness, ends-after-start).
- **B4** `app/services/playing_schedule_availabilities.rb` — `set_for_week!` (weekly replace) and `withdraw_week!` under `with_lock`; `CapReached` / `InvalidSlot` errors.
- **B5** Routes + controllers: nested `groups/:group_id/playing_schedules` and `organisations/:organisation_id/playing_schedules` (index/create); standalone `playing_schedules` with `show`, `update`, `close`, `reopen`, `PUT availability`, `DELETE availability`; shared concerns `PlayingSchedulesApi` (gates) + `PlayingSchedulesPayloads` (payloads).
- **B6** Tests, **39 passing**: models 9, service 7, race 2 (non-transactional, mirrors the repo's concurrency pattern), controller 19.
- **B7** Comment updates on `Group`, `Organisation`, `Account` (playing-community role + new associations; comment-only).

## 2. How the approved rules are enforced (server-side, all tested)

- **Exactly one owner:** model validation **and** the `playing_schedules_single_owner` DB check (verified by inserting past the model).
- **Cap:** `set_for_week!` takes a row lock (`with_lock`), recounts `DISTINCT account_id` inside the lock, and raises `CapReached` for a new participant when `count >= max_participants`. First committer wins the last place; the loser re-acquires the lock, recounts, and gets `CapReached` — proven by the two-thread race test.
- **Limit reached:** 422 `{ errors: ["Schedule is full (x / y participants)"], error_code: "schedule_full", participants_count, max_participants }`.
- **Withdrawal:** never refused while open; frees the place immediately (recount sees it — tested). Refused with `Schedule is closed` when closed.
- **Participants keep editing while full:** an existing participant bypasses the cap check (tested).
- **Cap edits:** raise anytime; lowering below the current count → 422 `cannot be lower than the number of current participants (x)`.
- **Grid settings lock:** slot/window/timezone/`starts_on` refused once anybody answered, so stored instants are never orphaned.
- **Invented slots refused:** submissions matched against the derived grid; unknown `(slot_date, starts_at)` → 422.
- **Identity:** rows reference `accounts.id` only; `PlayerProfile` participation impossible (tested).

## 3. Authorization (verified by tests)

Eligibility via `GroupMembership.active.for_user_subjects(user)` / `OrganisationMembership.active.for_user_subjects(user)` on the resolved owner (account or linked-profile subjects). Hidden-record contract: non-members get **404** on show/list/create, including cross-owner probes (group-only member → organisation schedule = 404, and vice versa). Management (update/close/reopen): creator, group owner, organisation owner/administrators (account- or profile-keyed), site oversight; ordinary members → 403. Unauthenticated → 401.

## 4. Verification actually executed

```
bin/rails db:migrate                 # applied both migrations (dev)
bin/rails db:test:prepare            # test schema updated
bin/rails test test/models/playing_schedule_test.rb \
  test/services/playing_schedule_availabilities_test.rb \
  test/services/playing_schedule_availability_race_test.rb
  => 20 runs, 66 assertions, 0 failures, 0 errors, 0 skips
bin/rails test test/controllers/api/v1/playing_schedules_controller_test.rb
  => 19 runs, 74 assertions, 0 failures, 0 errors, 0 skips
bin/rails test                       # full suite: 2689 runs; 28 failures + 2 errors
  => all pre-existing on main (same failures with feature changes stashed)
bin/rails routes | grep playing_schedule   # all routes registered as designed
```

Not yet executed: RuboCop/Brakeman (Phase 6 QA), production deployment.

## 5. Contract deltas from Phase 2

Two refinements: (a) withdrawal is **also** refused on a closed schedule (a change to availability, per the lifecycle rule); (b) `PUT availability` ignores any client-sent `ends_at` — the grid's instants are authoritative.

## 6. Files created or changed

Created: 2 migrations; 2 models; the service; 3 API controllers; 2 concerns; 4 test files.
Changed: `app/models/{group,organisation,account}.rb` (associations + comments), `config/routes.rb` (new resources), `db/schema.rb` (via migration).
