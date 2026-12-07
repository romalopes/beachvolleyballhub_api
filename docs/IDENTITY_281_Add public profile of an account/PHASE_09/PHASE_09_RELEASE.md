# Phase 9 - End-to-End Validation and Release

## Goal
Verify the complete Public Profiles and Sports Portfolios feature as a complete product experience and release safely.

## Test Matrix

### Account Role Combinations
| Account Type | Player Profiles | Coach Profiles | Expected Tabs |
|--------------|----------------|----------------|---------------|
| Basic | 0 | 0 | Profile, Dashboard, About |
| Player only | 1 | 0 | Profile, Player, Dashboard, About |
| Multi-player | 3 | 0 | Profile, Player (multi), Dashboard, About |
| Coach only | 0 | 1 | Profile, Coach, Dashboard, About |
| Multi-coach | 0 | 2 | Profile, Coach (multi), Dashboard, About |
| Player + Coach | 2 | 1 | Profile, Player, Coach, Dashboard, About |
| Unlinked profiles | 2 (no account) | 1 (no account) | N/A (no public page) |

### Viewer Types
| Viewer | Public Sections | Private Sections | History Entries | Photos/Videos |
|--------|----------------|------------------|-----------------|---------------|
| Anonymous | YES | NO (404) | public only | public only |
| Stranger (signed-in) | YES | NO (404) | public only | public only |
| Owner | YES | YES | all | all |
| Admin/Curator | YES | YES | all | all |
| Coach (peer) | YES | NO | public only | public only |

### Provenance Checks
- Official records: no "Self-reported" badge, sourced from BVBH records
- Self-reported entries: "Self-reported - Not official" badge visible
- Dashboard totals match sum of visible entries per kind
- Hidden records never appear in counts/charts

## Test Scenarios

### 1. Public Profile Access
- [x] Anonymous GET /api/v1/profiles/:slug returns 200 for public profile
- [x] Anonymous GET /api/v1/profiles/:slug returns 404 for private profile
- [ ] Signed-in stranger gets same 404 for private
- [x] Owner sees private profile content
- [x] Admin sees all profiles

### 2. Tab Navigation
- [ ] Profile tab loads by default
- [ ] Player/Coach tabs only appear when profiles exist
- [ ] Dashboard tab always visible
- [ ] Photos/Videos tabs appear when section_public? returns true
- [ ] Tab keyboard navigation (arrows, Home/End)
- [ ] URL updates with ?tab= parameter

### 3. Portfolio Content
- [ ] Player tab shows tournament history (official)
- [ ] Player tab shows training history (opt-in only)
- [ ] Player tab shows self-reported entries with badge
- [ ] Coach tab shows experience/qualifications
- [ ] Coach tab shows players coached (privacy filtered)
- [ ] Self-reported entries display "Self-reported - Not official" badge
- [ ] Official entries have no badge

### 4. Owner Editor
- [ ] Edit profile fields (name, bio, nationality, languages, years, website)
- [ ] Toggle profile visibility (public/private)
- [ ] Per-section visibility toggles
- [ ] Avatar upload (max 10MB, image/*)
- [ ] Cover image upload (max 10MB, image/*)
- [ ] Preview button opens /profiles/:slug in new tab
- [ ] Save persists to PATCH /me/public_profile
- [ ] Preview shows private sections for owner only

### 5. History Entry CRUD
- [ ] Create self-reported entry (all kinds)
- [ ] Edit own entry (title, dates, visibility, notes)
- [ ] Delete own entry
- [ ] Cannot create/edit/delete another users entries (403)
- [ ] Entries appear in correct portfolio tab
- [ ] Visibility respected in public view

### 6. Dashboard
- [ ] Player stats match player portfolio counts
- [ ] Coach stats match coach portfolio counts
- [ ] Official vs self-reported split displayed
- [ ] Year histogram data matches entries
- [ ] Role selector appears for dual-role accounts
- [ ] Empty states show helpful messages

### 7. Media Galleries
- [ ] Photos tab shows public photos only
- [ ] Videos tab shows published/shared videos only
- [ ] Owner sees all photos/videos in editor
- [ ] Avatar/cover upload works (max 10MB, image/*)
- [ ] Avatar/cover delete works
- [ ] Lightbox navigation (keyboard accessible)

### 8. Privacy and Security
- [ ] Private profile returns 404 (not 403)
- [ ] Private sections return 404 for non-owners
- [ ] History entry visibility respected
- [ ] Private photos/videos not in public galleries
- [ ] Avatar/cover URLs not guessable (signed URLs)
- [ ] Rate limiting enforced on public endpoints

### 9. SEO and Crawlers
- [ ] Public profile has title, meta description, og tags
- [ ] Private profile has noindex, nofollow
- [ ] Canonical URL is /profiles/:slug
- [ ] Crawler HTML page returns OG tags for social sharing

### 10. Accessibility
- [ ] Tab navigation works (Tab, arrows, Home/End)
- [ ] Focus visible on all interactive elements
- [ ] Color contrast >= 4.5:1
- [ ] Screen reader announces tab changes
- [ ] Images have alt text
- [ ] Focus trap in editor modal

### 11. Rate Limiting and Abuse
- [ ] /profiles/:slug throttled at 60/min/IP
- [ ] /me/public_profile throttled at 30/min/user
- [ ] 429 response has Retry-After header

## Migration and Deployment

### Migration Order
1. 20261201000000_backfill_slugs (slug backfill)
2. 20261202000000_create_account_profiles (account_profiles table)
3. 20261203000000_create_profile_history_entries (profile_history_entries table)

### Rollback Verification
- db:rollback reverses each migration cleanly
- No data loss on rollback (data preserved in columns)
- Feature flag off hides all new endpoints

### Rollout Plan
1. Feature flag public_profiles_enabled = false (default)
2. Enable for admins/curators, test in staging
3. Enable for owners, internal dogfooding
4. Enable for public, production launch
5. Monitor 404 rate, p95 latency, 429 rate

## Monitoring and Alerts

### Key Metrics
- /profiles/:slug 200/404 rate
- /me/public_profile error rate
- p95 latency for public/owner endpoints
- 429 rate limit hits
- ActiveStorage upload success rate

### Alerts
- 404 rate > 10% on public profiles
- p95 > 500ms on public endpoints
- 429 rate > 1% of requests
- Sentry error rate spike

## Release Checklist

### Pre-Release
- [x] All migrations applied to development
- [ ] Feature flag off in production
- [ ] CDN cache purged for /profiles/*
- [ ] Rack::Attack config deployed
- [ ] Sentry alerts configured
- [ ] Rollback plan documented

### Launch
- [ ] Enable flag for admins/curators
- [ ] Internal testing (24h)
- [ ] Enable for all owners
- [ ] Public launch (flag = true)
- [ ] Monitor metrics (1h, 24h, 1w)

### Post-Launch
- [ ] Verify no regression in existing features
- [ ] Check Sentry for new errors
- [ ] Review 404/429 rates after 24h
- [ ] Document any hotfixes needed

## Rollback Plan
1. Set AppSetting public_profiles_enabled = false
2. If critical: db:rollback last 3 migrations
3. Purge CDN cache for /profiles/*
4. Communicate to users (status page)
5. Post-mortem within 48h
