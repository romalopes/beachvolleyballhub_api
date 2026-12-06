# PHASE 07 — QA, Documentation and Rollout

## Goal
Validate the complete feature, protect existing location functionality, and prepare a safe release.

## Exit Criteria
- All relevant tests pass (backend models/controllers/policies, frontend lint/test/build).
- Privacy review is complete: private data never reaches unauthorized API, profile, map, cache, or search responses.
- Migration up/down checked in a safe test environment.
- Existing Location search/proposal/moderation workflows have no regression.
- No GPS tracking or country-capital marker behaviour was introduced.
- Implementation status documented.

## QA Checklist

### Backend
- [ ] `bin/rails test test/models/account_location_test.rb` — all 18 pass
- [ ] `bin/rails test test/services/account_locations/replacer_test.rb` — all 6 pass
- [ ] `bin/rails test test/policies/account_location_policy_test.rb` — all 14 pass
- [ ] `bin/rails test test/controllers/api/v1/account_locations_controller_test.rb` — all pass
- [ ] `bin/rails test` full suite — no regressions (14 pre-existing failures unrelated)
- [ ] Migration `db:rollback` and `db:migrate` — verified
- [ ] Partial unique index and check constraints work via direct SQL assertions
- [ ] `Replacer` transactional integrity — retry on `RecordNotUnique`

### Frontend
- [ ] `npm run lint` — clean (any pre-existing warnings are not related)
- [ ] `npm test` — vitest passes (pre-existing failures unrelated to ACL)
- [ ] `npm run build` — TSC and Vite build succeed
- [ ] TypeScript strict mode — no errors

### Privacy Review
- [ ] Owner sees all visibilities (public/friends/private) on their own page
- [ ] Public anonymous view shows only `public` active assignments (or empty if no account)
- [ ] Private assignment IDs/names/coordinates never appear in public API responses
- [ ] Cache headers correct: `private, no-store` on owner, `public, max-age: 300` on public
- [ ] No GPS permission prompts, device location tracking, or raw GPS storage
- [ ] Country-only Origin or capital-city marker behaviour NOT introduced
- [ ] Friends disabled in UI and denied in backend MVP

### Regression
- [ ] Existing Location search/proposal/moderation workflows still work
- [ ] PlayerProfile/CoachProfile/profile detail pages unchanged/unaffected
- [ ] Identity page behaviour unchanged aside from added LocationsSection
- [ ] No new database tables or columns beyond `account_locations`

## Documentation
- [ ] `docs/IDENTITY_272_ACCOUNT_LOCATIONS/README.md` — implementation summary
- [ ] `docs/IDENTITY_272_ACCOUNT_LOCATIONS/PHASE_01_DATABASE_AND_MODEL.md` — database model
- [ ] `docs/IDENTITY_272_ACCOUNT_LOCATIONS/PHASE_02_ACCOUNT_LOCATIONS_API.md` — API contract
- [ ] `docs/IDENTITY_272_ACCOUNT_LOCATIONS/PHASE_03_PRIVACY_AND_AUTHORIZATION.md` — privacy gate
- [ ] `docs/IDENTITY_272_ACCOUNT_LOCATIONS/PHASE_04_IDENTITY_FRONTEND.md` — UI plan
- [ ] `docs/IDENTITY_272_ACCOUNT_LOCATIONS/PHASE_05_PERSONAL_LOCATIONS_MAP.md` — map plan
- [ ] `docs/IDENTITY_272_ACCOUNT_LOCATIONS/PHASE_06_PUBLIC_PROFILE_AND_DASHBOARD.md` — public surfaces
- [ ] `docs/IDENTITY_272_ACCOUNT_LOCATIONS/PHASE_07_QA_AND_ROLLOUT.md` — this file
- [ ] `docs/IDENTITY_272_ACCOUNT_LOCATIONS/IMPLEMENTATION_STATUS.md` — status tracker

## Rollout Notes
- Feature can be feature-flipped by the presence of the `account_locations` table and API routes.
- No breaking changes to existing endpoints.
- Authentication still via `Current.user` as before.
- Existing location functionality (venues, organisation locations, training sessions) completely unaffected.
- Rollback = `db:rollback` (drops table, removes model/service/controller/policy/tests).