# Phase 8 — SEO, Caching, Rate Limiting, Accessibility & Production Hardening

## Goal
Prepare public profiles for reliable production use with proper SEO, caching, security, and accessibility.

## SEO & Meta Tags

### Frontend (React Helmet Async)
- `PublicProfile.tsx` includes `Helmet` with:
  - `<title>` - Profile display name + "BeachVolleyballHub"
  - `<meta name="description">` - Bio or auto-generated summary
  - `<link rel="canonical">` - `/profiles/:slug`
  - Open Graph tags: `og:title`, `og:description`, `og:image`, `og:url`, `og:type: profile`
  - Twitter Card: `summary_large_image`
  - `noindex` when profile is private

### Backend (Rails) - Crawler HTML Page
- `Public::ProfilesController#show` renders HTML with OG tags for crawlers
- Mirrors `Public::WeatherSharesController` pattern
- `Cache-Control: public, max-age=300, stale-while-revalidate=60`
- `Vary: Accept` header

## Caching Strategy

### Response Headers
- **Anonymous public profiles**: `Cache-Control: public, max-age=60, stale-while-revalidate=30`, `Vary: Accept`
- **Owner preview / personalized**: `Cache-Control: private, no-store`, `Vary: Accept`
- **Media files**: `Cache-Control: public, max-age=31536000, immutable` (ActiveStorage)

### Fragment Caching
- Dashboard summary cached with key: `dashboard/#{account_id}/#{viewer_id || 'anon'}/#{updated_at}`
- Portfolio entries cached per profile with visibility-aware keys

### Cache Invalidation
- `AccountProfile` touch on update invalidates dashboard/portfolio caches
- `ProfileHistoryEntry` touch invalidates portfolio caches

## Rate Limiting (Rack::Attack)

### Throttles
- `/api/v1/public_profiles` - 60 req/min per IP
- `/me/public_profile` - 30 req/min per user
- `/me/public_profile/avatar` - 10 req/min per user
- `/me/public_profile/history_entries` - 60 req/min per user

### Safelists
- Health checks (`/health`, `/health/detailed`)
- Stripe webhooks (`/api/v1/webhooks/stripe`)
- Internal monitoring IPs

### Response Format
```json
{
  "error": "Rate limit exceeded. Please try again later.",
  "retry_after": 60
}
```
Headers: `Retry-After`, `X-RateLimit-Limit`, `X-RateLimit-Remaining`, `X-RateLimit-Reset`

## Database Indexes

### ProfileHistoryEntry
- `add_index :profile_history_entries, [:player_profile_id, :visibility, :starts_on]`
- `add_index :profile_history_entries, [:coach_profile_id, :visibility, :starts_on]`
- `add_index :profile_history_entries, [:account_id, :visibility, :kind]` (via joins)

### AccountProfile
- `add_index :account_profiles, :profile_visibility`
- `add_index :account_profiles, :account_id` (existing)

## Accessibility (WCAG 2.1 AA)

### Tab Navigation
- `role="tablist"` / `role="tab"` / `role="tabpanel"`
- `aria-selected`, `aria-controls`, `aria-labelledby`
- Arrow keys (←/→) navigate tabs, Home/End jump to first/last
- Tab panel focus management

### Color Contrast
- All text meets 4.5:1 ratio against background
- Focus indicators visible (3px outline, offset 2px)
- Status indicators not color-only (icons + text)

### Semantic HTML
- `<header>`, `<nav>`, `<main>`, `<section>`, `<article>`
- `<h1>`–`<h6>` hierarchy
- `alt` text on all images (avatar, gallery photos, video thumbnails)
- Form labels associated with inputs (`htmlFor` / `<label>`)

### Screen Readers
- `aria-label` on icon-only buttons
- `aria-live="polite"` for dynamic content (save status, load spinners)
- `aria-hidden` on decorative elements

### Keyboard Focus
- Visible focus ring on all interactive elements
- Logical tab order
- Skip link: "Skip to main content"

## Media Security

### ActiveStorage Authorization
- Private photos/videos served via controller action (not direct blob URLs)
- `GET /me/public_profile/photos/:id/redirect` → 302 to signed blob URL (TTL 5 min)
- Thumbnails/variants protected by same authorization
- Original files never directly accessible without authorization

### Blob URL Protection
- `rails_representation_url` with `disposition: :attachment` for downloads
- Signed IDs with expiration (5 min for private, 1 hour for public)
- `content_disposition: inline` for gallery display

## Logging & Monitoring

### Request Logging
- Public profile views logged with: `slug`, `viewer_type` (anon/owner/stranger), `ip` (hashed)
- Private data (bio, email, phone) never logged
- `filter_parameters` includes: `bio`, `website`, `languages`, `nationality`, `section_visibility`

### Error Tracking
- Sentry captures with `user.id` context (not email)
- Profile slug included in breadcrumbs
- 404s on private profiles not alerted (expected behavior)

## Feature Flag
- `AppSetting['public_profiles_enabled']` - Gradual rollout
- Admin → Curator → Owner → Public

## Deployment Checklist
- [ ] Run migration for slug backfill
- [ ] Verify ActiveStorage R2 configuration
- [ ] Configure Rack::Attack in production
- [ ] Set `AppSetting['public_profiles_enabled'] = true` in staging
- [ ] Monitor `/profiles/:slug` 404 rate (< 5%)
- [ ] Monitor `public_profiles` endpoint p95 latency (< 200ms)
- [ ] Verify `Cache-Control` headers in staging
- [ ] Run axe-core accessibility audit
- [ ] Test with screen reader (NVDA/VoiceOver)
- [ ] Verify `robots.txt` allows `/profiles/`

## Rollback Plan
- Feature flag off → `public_profiles_enabled = false`
- Migration rollback: `db:rollback` (reversible)
- CDN cache purge for `/profiles/*`