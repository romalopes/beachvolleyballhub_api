# Phase 9 — Validation and release

## Automated coverage

- 21 IDENTITY-281 backend tests, 107 assertions: all pass.
- 6 new frontend tests across public page, tabs and dashboard: all pass.
- Frontend TypeScript and production build: pass.
- Full backend suite: remaining ranking/weather/slug failures are pre-existing and unrelated; the new AppSetting expectation was fixed and passes independently.
- Full frontend suite: new tests pass; existing weather-advisor and other unrelated failures remain.

## Viewer matrix verified

| Viewer | Public profile/section | Private profile/section |
|---|---|---|
| Anonymous | 200, public DTO | 404 |
| Signed-in stranger | 200, public DTO | 404 |
| Owner | 200, authorized data | 200 |
| Admin/curator | 200 | 200 |

Also covered: training opt-in, coached-player name privacy, owner-only writes, public-only account locations, media-byte authorization, official/self-reported provenance, dashboard reconciliation, and public-read kill switch.

## Deployment order

1. Review and apply slug backfill, account-profile and history migrations.
2. Apply `20261208000001_create_profile_photos`.
3. Verify ActiveStorage/R2 credentials and CORS.
4. Deploy API and SPA together (new typed API contracts).
5. Keep `public_profiles_enabled=false` for a dark deployment if desired; owners can still prepare profiles.
6. Test staging as anonymous, stranger, owner, admin and curator, then enable public reads.
7. Verify CDN/proxy behavior for `/profiles/*`, `/public_profiles/*`, and authorized media.

## Rollback

Set `public_profiles_enabled=false` to disable anonymous reads immediately. Revert API/SPA together if contracts must roll back. Do not roll back the photo migration after owners have uploaded gallery data without a data-preservation plan.

## Intentional limitations

- Public pages are Account-based; unlinked player/coach profiles have no public page.
- Friends/followers/blocking and friends-only public sections are deferred until a social graph exists.
- No official-record editing or self-reported verification workflow is implied.
- Production monitoring, screen-reader audit, and staged rollout remain operational release tasks.
