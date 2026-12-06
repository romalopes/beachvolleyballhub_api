# PHASE 03 — Privacy and Authorization

## Goal
Establish privacy-safe backend behaviour before public profiles or maps consume the data.

## Acceptance Criteria
- Public responses contain public assignments only.
- Friends/private never visible to unrelated users.
- Owner can access private assignments.
- No hidden data is sent and merely hidden by frontend.
- Shared cache cannot expose owner-specific responses.

## Changes

### Policy: `app/policies/account_location_policy.rb`
- Owner sees all their assignments regardless of visibility.
- Public/unrelated users see only `public` active assignments.
- `friends` is denied to everyone except the owner in MVP (backend denies, UI disables).
- Admin/Curator does **not** automatically bypass private visibility.
- DB queries filter `visibility` before serialization.
- Private records omitted entirely from public payloads.
- Owner-specific responses get `private/no-store` cache headers.

### Controller Callbacks
- `response.headers["Cache-Control"] = "private, no-store"` on owner create/update/index
- `response.headers["Vary"] = "Authorization"` on owner responses
- Public anonymous responses: `Cache-Control: public, max-age: 300`

### Model Scopes
- `AccountLocation.publicly_visible → { active.where(visibility: "public") }`
- Used for public profile integration and public map payloads

## Tests
- `test/policies/account_location_policy_test.rb` — 14 tests covering:
  - Owner can see/manage all their assignments
  - Other users cannot see private/friends assignments
  - Admin/Curator cannot bypass private visibility
  - Scope returns correct assignments
  - `publicly_visible` scope only returns public active assignments