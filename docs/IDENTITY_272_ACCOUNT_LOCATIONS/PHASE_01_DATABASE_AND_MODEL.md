# PHASE 01 — Database and Domain Model

## Goal
Implement the `AccountLocation` assignment model with database-enforced integrity.

## Acceptance Criteria
- Every role references a canonical `Location`.
- No `country_code` column on `AccountLocation`.
- At most one active assignment per account and role, including concurrent writes.
- Invalid roles/visibility rejected at model and database levels.
- Foreign keys enforced and existing `Location` behaviour preserved.

## Changes

### Migration: `db/migrate/20261206084013_create_account_locations.rb`
- `t.references :account, null: false, foreign_key: true`
- `t.references :location, null: false, foreign_key: true`
- `t.string :role, null: false` — check constraint: `role IN ('origin','base','current')`
- `t.string :visibility, null: false, default: "private"` — check constraint: `visibility IN ('public','friends','private')`
- `t.timestamptz :ended_at` — `nil` means active
- Partial unique index: `[:account_id, :role] WHERE ended_at IS NULL`

### Model: `app/models/account_location.rb`
- `belongs_to :account`, `belongs_to :location`
- Validations: `inclusion: { in: %w[origin base current] }`, `inclusion: { in: %w[public friends private] }`, default `visibility: "private"`
- `validate :location_is_usable` → `location.usable_by?(account)`
- `validate :unique_active_per_account_and_role, on: :create`
- Scopes: `active → { where(ended_at: nil) }`, `by_role(role)`, `ordered → { order(:role, :created_at) }`, `publicly_visible → { active.where(visibility: "public") }`

### Model Associations
- `app/models/account.rb`: `has_many :account_locations, dependent: :destroy`, `has_many :active_account_locations → { where(ended_at: nil) }, class_name: "AccountLocation"`
- `app/models/location.rb`: `has_many :account_locations, dependent: :restrict_with_error`

## API
- `GET /api/v1/account/locations` — list owner's assignments
- `POST /api/v1/account/locations` — create or replace via `AccountLocations::Replacer`
- `PATCH /api/v1/account/locations/:id` — visibility-only or location replacement
- `DELETE /api/v1/account/locations/:id` — end active assignment (`ended_at`)

## Privacy
- Owner sees all visibilities; public scope returns only `active.where(visibility: "public")`
- Cache: `private, no-store` on owner responses