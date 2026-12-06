# PHASE 04 — Identity Frontend Management

## Goal
Provide the Account owner with a clear interface for managing the three locations (Origin, Base, Current).

## Acceptance Criteria
- Origin is a canonical Location, normally city/town.
- Base and Current use the same selector.
- All assignments store `location_id`.
- No country-only Origin control.
- Friends cannot be selected.
- New assignments default to Private.

## Changes

### API: `src/api.ts`
- `AccountLocation` interface (id, role, visibility, ended_at, created_at, location)
- `AccountLocationInput` interface (role, location_id, visibility?)
- `accountLocations(): AccountLocation[]`
- `createAccountLocation(data: AccountLocationInput): AccountLocation`
- `updateAccountLocation(id: number, data: Partial<AccountLocationInput>): AccountLocation`
- `deleteAccountLocation(id: number): void`

### Components: `src/components/identity/LocationsSection.tsx`
- Mounted in `Identity.page` under `.identity-grid`
- Three cards: Origin, Base, Current
- Shared `LocationSearchSelect` component reusing `api.locations()` + `api.createLocation()` proposal flow
- Per-card visibility: Private/Public/Friends(disabled with "coming later" explanation)
- Default new assignments to Private
- Loading, empty, no-results, proposal-pending, saving, validation, error states
- Replace and remove interactions
- Prevent duplicate submissions
- Refresh client state after successful changes
- Responsive layout, accessible

### Components: `src/components/identity/LocationCard.tsx`
- Individual card for each role
- Edit mode: search propose location, visibility selector, save/cancel
- Display mode: show selected Location name/locality/country, `LocationMap` iframe, visibility badge, Edit/Remove actions
- Empty state: "No X set" + Add button
- Map: reuse `src/components/locations/LocationMap` (Google Maps Embed API, single place)

### Styles: `src/index.css`
- `.account-locations-grid`, `.account-location-card`, `.account-location-header`, `.account-location-title`, `.account-location-icon`, `.account-location-title h3`, `.account-location-title p`, `.account-location-error`, `.account-location-edit`, `.account-location-search`, `.account-location-search label`, `.account-location-search input`, `.account-location-search input:focus`, `.account-location-spinner`, `.account-location-search-error`, `.account-location-results`, `.account-location-results ul`, `.account-location-results li`, `.account-location-results li strong`, `.account-location-results li span`, `.account-location-propose`, `.account-location-visibility`, `.account-location-visibility label`, `.account-location-visibility select`, `.account-location-visibility select:focus`, `.account-location-visibility-hint`, `.account-location-actions`, `.account-location-display`, `.account-location-info`, `.account-location-info strong`, `.account-location-info > span`, `.account-location-meta`, `.visibility-badge`, `.visibility-badge.visibility-private`, `.visibility-badge.visibility-public`, `.visibility-badge.visibility-friends`, `.account-location-empty`, `.account-location-empty-icon`, `.account-location-empty p`, `.account-location-loading`, `.account-location-loading .account-location-spinner`

### Integration: `src/pages/Identity.tsx`
- `<LocationsSection />` mounted in the `.identity-grid` detail-section
- Positioned after the account context section and before the merged profiles section

## Tests
- Component render tests for each card state
- Search/select/proposal flow tests
- Visibility selector tests (Private/Public/Friends disabled)
- Default Private assertion
- Remove test
- Loading/empty states tests
- Integration test: Identity page loads with LocationsSection