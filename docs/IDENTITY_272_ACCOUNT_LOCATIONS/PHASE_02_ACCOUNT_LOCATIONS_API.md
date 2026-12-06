# PHASE 02 — Account Locations API

## Goal
Allow an authenticated account to manage its own location assignments (Origin, Base, Current).

## Acceptance Criteria
- Cannot read or modify another account's private assignments.
- Client cannot assign records to another account using `account_id`.
- Replacement leaves no duplicate active role.
- API errors follow project conventions.
- All roles use `location_id`.

## Changes

### Routes: `config/routes.rb`
```ruby
resources :account_locations, path: "account/locations", only: %i[index create update destroy]
```

### Controller: `app/controllers/api/v1/account_locations_controller.rb`
- `before_action :require_authentication`; resolve `Current.user.account` (404 if nil)
- `index` — owner's active + history assignments, `includes(:location)`, `location_summary`
- `create` — `AccountLocations::Replacer.call` (create-or-replace transactional); 422 on validation error, 404 location not found, 422 unusable location, 409 on uniqueness race after retry
- `update` — visibility-only update in place (no history), or location change via `Replacer`; 404 assignment not found, 422 validation error
- `destroy` — end active assignment (`ended_at = Time.current`); 404 assignment not found

### Strong Parameters
`params.require(:account_location).permit(:role, :location_id, :visibility)`

### Service: `app/services/account_locations/replacer.rb`
- Transactional: end old active assignment → create new; `ActiveRecord::RecordNotUnique` retry once
- `MAX_RETRIES = 2`

### Policy: `app/policies/account_location_policy.rb`
- `index?` → `user.account.present?`
- `show?` → `account_owner?`
- `create?` → `user.account.present?`
- `update?` → `account_owner?`
- `destroy?` → `account_owner?`
- Scope: `resolve → scope.where(account: user.account) if user.account`

### Public Visibility Filter
- `AccountLocation.publicly_visible` scope: `active.where(visibility: "public")`
- When `params[:visibility] == "public"` and no `Authorization` header, return only public assignments for the signed-in account (or empty if no account)

## Tests
- `test/controllers/api/v1/account_locations_controller_test.rb` — auth, ownership/IDOR, invalid role/visibility, missing/unusable location, replacement, visibility-only update, default private, `account_id` ignored
- `test/policies/account_location_policy_test.rb` — owner access, other user denial, admin/curator cannot bypass, scope tests, publicly_visible scope