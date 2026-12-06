# Account Locations — Implementation Summary

## Feature Overview
BeachVolleyballHub accounts can now save three personal location assignments:
- **Origin** — where the user comes from (city/town)
- **Base / Main Location** — where the user usually plays or trains
- **Current Location** — where the user is currently playing or staying

Each assignment references a canonical `Location` record from the shared catalogue. No duplicate geography model is created.

## Key Decisions
- **Ownership**: Account-owned, derived from `Current.user.account`. Client never supplies `account_id`.
- **Roles**: Exactly `origin`, `base`, `current`. One active assignment per account and role (enforced by partial unique index).
- **Visibility**: `public`, `friends`, `private` per assignment, default `private`. `friends` disabled in MVP.
- **History**: Previous assignments retained via `ended_at` when replaced.
- **Map**: Per-card Google Maps Embed API iframe (no new map infrastructure).
- **Origin representation**: Reuses existing `Location` catalogue (type `other` + `locality`/`country_code`). No `TYPES` change.

## API Endpoints
| Method | Endpoint | Description |
|--------|----------|-------------|
| `GET /api/v1/account/locations` | List account's assignments (owner-scoped) |
| `POST /api/v1/account/locations` | Create or replace an assignment |
| `PATCH /api/v1/account/locations/:id` | Update visibility or replace location |
| `DELETE /api/v1/account/locations/:id` | End/remove an active assignment |

## Database Constraints
- Partial unique index: `[:account_id, :role] WHERE ended_at IS NULL`
- Check constraints: `role IN ('origin','base','current')`, `visibility IN ('public','friends','private')`
- `Location→AccountLocation`: `dependent: :restrict_with_error` (no cascade delete)

## Frontend
- `<LocationsSection />` mounted in `Identity.page` under `.identity-grid`
- Three cards: Origin, Base, Current with shared location selector
- Per-card visibility selector (Friends disabled "coming later")
- Default Private. Loading/empty/proposal/saving/error states
- Replace and remove with history retention
- `LocationMap` reuse (single-place embed iframe)

## Test Coverage
- 40 backend tests (models, services, policies, controllers) — all pass
- Frontend TypeScript strict mode — clean
- `npm run build` — success
- Migration round-trip (up/down) — verified

## Privacy
- Owner sees all visibilities (public/friends/private)
- Public surfaces see only `public` active assignments
- Private/data never reaches unauthorized browsers/maps/cache
- Cache headers: `private, no-store` on owner responses, `public, max-age: 300` on public anonymous responses