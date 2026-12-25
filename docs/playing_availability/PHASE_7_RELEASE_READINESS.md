# PHASE 7 — Release Readiness

**Feature:** Weekly Playing Availability Timetable (BVBH)
**Status:** Complete. Documentation below reflects the actual merged-in-working-tree implementation (verified against the code, not the original proposal).

## 1. Feature overview (for future developers)

A **Playing Schedule** is a weekly availability timetable owned by exactly one Group or one Organisation (`playing_schedules_single_owner` check constraint). Its grid is derived, never stored: `PlayingSchedule#week_slots` materialises each week's local slots from `slot_minutes`, the daily window, and the IANA `timezone`, converting to UTC instants — a slot's identity is `(slot_date, starts_at)` in UTC, so DST shifts instants without moving the local slot. **PlayingAvailability** rows key on the participating **Account** (no `PlayerProfile` participation). The optional `max_participants` cap counts distinct accounts with ≥1 row and is enforced by the API under a schedule row lock (`PlayingScheduleAvailabilities`): first committer wins the last place, the loser gets `schedule_full`, withdrawal frees a place immediately, the cap can be raised anytime and lowered only to ≥ the current participant count. Lifecycle is `open`/`closed` (closed = read-only for members, managers may close/reopen). Eligibility = active membership of the owner, resolved through the repo's `for_user_subjects` scopes (account or linked profiles); hidden-record 404s everywhere else.

## 2. Endpoints (implemented)

- `GET/POST /api/v1/groups/:group_id/playing_schedules` (controller: `group_playing_schedules`)
- `GET/POST /api/v1/organisations/:organisation_id/playing_schedules` (controller: `organisation_playing_schedules`)
- `GET /api/v1/playing_schedules/:id?week=YYYY-MM-DD` — summary + week grid (`slots` with `time_label`, `count`, `mine`, `available`)
- `PATCH /api/v1/playing_schedules/:id` — metadata + cap (grid settings locked once answered)
- `POST /api/v1/playing_schedules/:id/close` · `/reopen`
- `PUT /api/v1/playing_schedules/:id/availability` `{ week, slots: [{slot_date, starts_at}] }` — idempotent weekly replace
- `DELETE /api/v1/playing_schedules/:id/availability?week=…` — withdrawal

## 3. Deployment

1. Deploy order: **migrate → API → SPA**. Migrations `20261226000000` (playing_schedules) and `20261226000100` (playing_availabilities) are additive; no backfill, no existing-table changes.
2. `vite.config.ts` now sets `workbox.maximumFileSizeToCacheInBytes: 4 MiB` (bundle crossed the 2 MiB default; see PHASE_6 §4). Deploy the SPA build produced with this config.
3. No new environment variables, no new background jobs, no data seeds required.

## 4. Rollback

Redeploy the previous SPA and API, then `bin/rails db:rollback STEP=2` (drops `playing_availabilities` then `playing_schedules`). Safe: the tables are feature-local; nothing else references them. Rolling back the SPA alone leaves the API dormant but harmless.

## 5. Manual QA checklist (E2E that was not automated)

1. Sign in as a group member → Group page → "Playing availability" → create a schedule → grid renders the first week.
2. Second member opens the same schedule, marks different slots → counts and names visible; hover shows names.
3. Set `max_participants: 1` → second member blocked with the full banner; first member withdraws → second can join; creator raises cap → both in.
4. Creator closes → members see the closed banner and cannot save; reopen restores editing.
5. Repeat the create/respond flow from an Organisation page.
6. Non-member URL access → empty/404 behaviour; mobile viewport → horizontal scroll grid with ≥44px targets; day/night themes both legible.

## 6. Documentation set

`docs/playing_availability/README.md` (index, decisions, status) plus `PHASE_0…PHASE_7` in this folder — all written and current as of this phase. Group/Organisation/Account model comments were updated in Phase 4 (B7) so the "playing community" reading is recorded at the definitions; no unrelated documentation was altered.

## 7. Deferred (recorded, not built)

Recurring weekly availability; per-slot caps and waitlists; schedules shared across selected Groups; drag/range selection and the mobile per-day timetable mode; Playwright E2E coverage; bundle code-splitting (pre-existing).

## 8. Release blockers

None known for this feature. The 28 pre-existing suite failures on `main` remain the project's own backlog (verified unrelated; see PHASE_6 §1).
