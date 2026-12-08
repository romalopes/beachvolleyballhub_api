# Phase 6 — Photos and videos

## Photo model

`ProfilePhoto` is a persisted gallery row with `account_profile_id`, caption, date, visibility, position and featured state. Visibility is a constrained database column, not ActiveStorage metadata.

Migration: `20261208000001_create_profile_photos.rb`.

- JPEG/PNG/WebP only, maximum 10 MB, maximum 30 gallery photos.
- One featured photo per account profile (partial unique index plus model guard).
- Original image bytes use the existing ActiveStorage/R2 configuration.
- No image variants are required, so the feature does not depend on local libvips.

## Media authorization

Avatar, cover and gallery images are streamed by authorized controller actions. The API returns endpoint paths, not permanent signed blob URLs. Private media returns 404 to anonymous/strangers and works for authorized owners/managers.

The React `AuthorizedImage` fetches media with the same bearer/test-access headers as other API calls and revokes object URLs on cleanup.

## Videos

Videos reuse `Video` and polymorphic `VideoReference`; `AccountProfile` is a reference target. Public galleries include only published/shared references. Removing a profile reference never deletes a video used elsewhere.

## Owner API

- `GET/POST/PATCH/DELETE /api/v1/me/public_profile/photos`
- `PATCH /api/v1/me/public_profile/photos/reorder`
- `GET/POST/PATCH/DELETE /api/v1/me/public_profile/videos`

## Verification

`test/controllers/api/v1/profile_media_test.rb` covers upload, content validation, public/private listing, authorized bytes, cross-account denial, and video visibility. Frontend gallery components include an accessible lightbox and existing provider-aware `VideoPlayer`.
