# Phase 1 — Public identity and read API

## Delivered

- Added `AccountProfile` with display name, bio, nationality, languages, experience, website, profile visibility and per-section visibility.
- Added slug backfill and slug validation. Public URLs use `/profiles/:slug`; numeric IDs remain a compatibility fallback.
- Added anonymous read endpoints under `/api/v1/profiles/:slug` and authenticated owner endpoints under `/api/v1/me/public_profile`.
- Added `AccountProfilePolicy`: public profiles are anonymous-readable; private profiles return 404 except for owners/admins/curators.
- Default visibility is `private`. Public profile visibility is distinct from player/coach catalogue `shared/private` visibility.

## Privacy contract

- A private profile is indistinguishable from a missing profile (404).
- Hidden sections are omitted from tab metadata and their endpoints return 404.
- Contact details, addresses and private/friends locations are never serialized.
- `friends` remains an `AccountLocation` value for future social support; it is not public-profile visibility.

## Main files

- `app/models/account_profile.rb`
- `app/policies/account_profile_policy.rb`
- `app/controllers/api/v1/public_profiles_controller.rb`
- `app/controllers/api/v1/me/public_profiles_controller.rb`
- `db/migrate/20261202000000_create_account_profiles.rb`

## Verification

Owner/anonymous/stranger/admin/curator behavior is covered by `test/controllers/api/v1/public_profiles_controller_test.rb`.
