# Phase 2 — Public profile page and locations

## Delivered

- Public React route `/profiles/:slug`, outside authenticated routes.
- Profile-first tabs with Player/Coach shown only for matching role profiles.
- URL-selected tabs (`?tab=player`) with loading, error and 404 states.
- Responsive header with authorized avatar/cover images and role badges.
- Keyboard-accessible tabs: arrows, Home/End, ARIA tablist/tab/tabpanel relationships.
- About view with bio, languages, experience, website and account locations.

## Account locations

`AccountProfile#public_locations` returns only active `AccountLocation` rows whose visibility is exactly `public`. Ended, `friends`, and `private` rows are excluded. The payload deliberately omits precise addresses and coordinates.

## Main files

- `src/pages/PublicProfile.tsx`
- `src/components/profile/PublicProfileHeader.tsx`
- `src/components/profile/ProfileTabs.tsx`
- `src/components/profile/ProfileAbout.tsx`
- `src/components/profile/AuthorizedImage.tsx`

## Verification

- `src/pages/PublicProfile.test.tsx` covers public details, locations, missing tabs, provenance and 404 behavior.
- `src/components/profile/ProfileTabs.test.tsx` covers keyboard navigation and ARIA state.
