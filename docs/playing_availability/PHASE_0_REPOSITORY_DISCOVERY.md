# PHASE 0 — Repository and Domain Discovery

**Feature:** Weekly Playing Availability Timetable (BVBH)
**Status:** Complete — no application code modified. Inspected 2026-12-25: `beachvolleyballhub_api` + `beachvolleyballhub`.

## 1. Approved decisions (fixed inputs, not re-opened)

1. A schedule belongs to either a Group or an Organisation — exactly one owner; both owner types ship in the first release.
2. Any active Group member can create a Group-owned schedule; all active Group members can respond.
3. Any active Organisation member can create an Organisation-owned schedule; all active Organisation members can respond.
4. Participation identity is the **Account**.
5. Optional **maximum participants** cap, set at creation; the **API is the enforcement point** (limit-reached, withdrawal, concurrent last-place behaviour).

## 2. Stack and conventions (verified)

- Rails `~> 8.1.3`, PostgreSQL, Puma, Solid* adapters, Active Storage (`Gemfile`).
- **Authorization:** Pundit app-wide (`pundit_user` = `Current.user`); 401 unauthenticated / 404 hidden-record on `show?` / 403 otherwise; API controllers also hand-roll membership before-actions (`app/controllers/application_controller.rb`).
- **Auth:** custom `has_secure_password` on `User`; `Current` request-store; SPA bearer token (`app/models/user.rb`).
- **API shape:** `api/v1` namespace; `render json:` camelCase payloads; errors `{ errors: [...] }` 422 / 409 conflict / 404 `{ error: "..." }`; payload builders in controllers or model `#metadata` — no AMS/JBuilder (`app/controllers/api/v1/groups_controller.rb`).
- **Pagination:** `include Pagination` → `paginate(relation)`. **Tests:** Minitest + fixtures; `bin/rails test`. **Linting:** `rubocop-rails-omakase`, `brakeman`. **Migrations:** Rails 8 style — FKs, unique/partial indexes, `check_constraint` in use. Jobs: Solid Queue — not needed here, availability writes are synchronous.

## 3. Identity and membership models (verified)

- **Account** (`app/models/account.rb`): `belongs_to :user`; `#full_name` via `ContactDetail`; `claimed? = user_id.present?` (staff-recorded accounts pre-login exist — irrelevant here, only signed-in users act); role delegates (`admin?`, `curator?`…); `group_memberships`/`organisation_memberships` are `restrict_with_error`.
- **Group** (`app/models/group.rb`): `status` active/archived, `visibility` shared/private, optional `organisation_id`, audit-only `created_by` (User). Ownership = the active `owner` **membership** (`#owner?` reads `group_memberships.owners`, partial unique index); `manageable_by?` = admin/curator/owner.
- **GroupMembership** (`app/models/group_membership.rb`): polymorphic `memberable` (Account/PlayerProfile/CoachProfile) + derived `account_id`; roles owner/coach/member; statuses pending/active/ended; `end_membership!` keeps history. **Eligibility scope to reuse:** `.active.for_user_subjects(user)`.
- **Organisation / OrganisationMembership**: roles owner/administrator/coach/member (`MANAGEMENT_ROLES = owner/administrator`), statuses pending/active/suspended/ended; one-active-owner validation + partial index; `OrganisationAccess` for manage/edit grants. **Eligibility scope to reuse:** `.active.for_user_subjects(user)` (already used by `GroupsController#active_member_of?`).
- **Outdated comments to update in Phase 7:** `Group` and `Api::V1::GroupsController` class comments still describe groups purely as a coach's *selection aid*; the feature makes a Group a playing community that owns member-facing schedules.
- `TrainingSession*`, `PlayerProfile`, `Location`, `Court`: inspected for integration only. Court/equipment/recurring/game-booking remain **out of scope** (confirmed).

## 4. Ownership modelling decision (evidence)

Polymorphism in this codebase is used for membership **subjects** (`memberable`), never for ownership of content; `Group belongs_to organisation` is an explicit FK and migrations already use `check_constraint` for exactly-one invariants. Phase 2 therefore uses **explicit nullable `group_id` / `organisation_id` FKs + a check constraint requiring exactly one**, plus a model validation with a readable error. No new polymorphic owner.

## 5. Routes and API placement (verified)

`config/routes.rb`: `resources :groups` and `resources :organisations` exist under `api/v1` with join/leave/members patterns; `GroupAnnouncement` (nested, owner-published, member-readable) is the closest precedent. No `playing_schedules` routes exist; a server-rendered `get "schedule"` page exists (`ScheduleController`), so SPA naming must not collide.

## 6. Frontend architecture (verified)

React + Vite + TypeScript SPA: single `src/api.ts` client (bearer token, `ApiValidationError` for `{ errors: string[] }`, typed exports); `react-router` in `src/App.tsx` with `AuthenticatedRoute`/`GroupCreatorRoute`/`ManagerRoute` guards; pages `Groups.tsx`, `GroupDetail.tsx`, `Organisations.tsx`, `OrganisationDetail.tsx`; month/agenda calendar components in `src/components/calendar/` (a weekly hours-grid is a new component family reusing existing tokens/theme); Vitest + RTL, Playwright E2E, `tsc -b && vite build`, ESLint; day/night theme must be respected.

## 7. Risks, gaps, assumptions

1. **Cap concurrency:** Postgres row-locking via `lock!` + in-transaction recount; no counter-cache convention exists — counted queries are the norm.
2. **Timezone:** schedule stores UTC `starts_at`/`ends_at` + per-schedule IANA `timezone`; weeks computed in that timezone; DST tests mandatory.
3. **Private groups:** schedule listing must honour `Group#visible_to_user?` and membership-only eligibility.
4. **Assumption (minor):** Monday-first weeks; per-schedule `slot_minutes` granularity (default 60).
5. Commands verified: API `bin/rails test`; frontend `npm run test`, `npm run build`, `npm run lint`.

## 8. Exit criteria

Both repositories inspected; architecture described with exact paths; no code changed; open items limited to the minor interpretation details above.
