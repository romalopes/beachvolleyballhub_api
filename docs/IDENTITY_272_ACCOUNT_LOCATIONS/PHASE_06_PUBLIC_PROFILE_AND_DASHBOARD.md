# PHASE 06 — Public Profiles and Dashboard Summary

## Goal
Display public Account locations in appropriate public profile surfaces and provide a compact Dashboard summary linking to Identity → Locations.

## Acceptance Criteria
- Public profiles show only assignments with `public` visibility.
- Hidden assignments are absent from serialized payloads (not just hidden by frontend).
- Dashboard does not bypass privacy.
- Existing profile/dashboard behaviour remains intact.
- Public maps receive only authorised public records.

## Changes

### Public Profile Integration
- The existing `me_controller` already serializes `PlayerProfile` and `CoachProfile` with their soft `visibility` (`shared`/`private`). 
- AccountLocations are a separate feature; for public profiles, only `visibility: public` active `AccountLocation` assignments are exposed.
- Add a helper/concern to filter AccountLocations by `visibility: public` when rendering public profiles.

### Dashboard Summary
- A compact summary showing Origin, Base, Current with links to Identity → Locations for editing.
- Only shows assignments with `public` visibility.
- Link text: "Manage your locations on your Identity page".
- Does not duplicate the full editor or proposal workflow.
- Does not fetch private data through a public endpoint.

### API Adjustment
- The `index` action in `AccountLocationsController` already supports `params[:visibility] == "public"` without auth to return public assignments for the signed-in account.
- Frontend can call `api.accountLocations()` authenticated for the owner's view, or use the public-filtered endpoint when displaying on public surfaces.

## Tests
- Backend: verify that public profile serialization only includes `public` AccountLocations
- Frontend: verify Dashboard summary only shows public assignments
- Integration: verify Public profile page + Dashboard behaviour

## Privacy Reminder
- Do not rely on frontend filtering. Any public map must use only the server-filtered public response.
- Private records must be absent from serialized payloads, not just hidden by CSS/JS.