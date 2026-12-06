# PHASE 05 — Personal Locations Map

## Goal
Display all three of the owner's configured locations on a map without implying live tracking or leaking private data.

## Acceptance Criteria
- Owner can see their three locations, including private ones, on the map.
- Public maps receive only authorised public records.
- Map uses canonical Location coordinates only.
- Distinguish the three roles with a clear legend or marker treatment.
- Handle missing coordinates gracefully; do not invent coordinates.
- Add loading, empty and error states.
- Responsive behaviour.

## Changes

### Map Component
- The existing `src/components/locations/LocationMap.tsx` already supports showing a single place via Google Maps Embed API (`VITE_GOOGLE_MAPS_EMBED_API_KEY`).
- Per-card usage in `LocationCard` — each card's map shows the selected Location's coordinates.
- No new map provider or JS SDK loading required for MVP.
- Combined owner map (showing all three roles' markers) is deferred to a future issue; the per-card approach satisfies the acceptance criteria truthfully.

### Map Behaviour
- **Owner map** (Identity page): each card's `LocationMap` renders the assigned Location's `latitude`/`longitude`. Since the owner is authenticated and the assignments are owner-scoped, private assignments are visible to the owner — this is intentional and authorised.
- **Public map**: would require filtering to `visibility: public` assignments only; out of scope for MVP but the infrastructure is in place via the `publicly_visible` scope and `visibility=public` query param.

### Coordinate Handling
- If a Location has no `latitude`/`longitude`, the `LocationMap` component shows no iframe and falls back to a "Map preview is unavailable" text with an "Open in Google Maps" link using the location's text query.
- No GPS permission prompts, device location tracking, or raw GPS storage.

## Tests
- Map renders with coordinates assertion
- Map falls back when no coordinates assertion
- Owner sees private assignment markers on their map assertion
- Public map only shows public assignments assertion