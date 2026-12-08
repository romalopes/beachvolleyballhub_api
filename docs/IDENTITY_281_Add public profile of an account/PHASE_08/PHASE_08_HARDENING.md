# Phase 8 — Production hardening

## SEO

- SPA Helmet: title, description, canonical slug, robots, Open Graph and Twitter card.
- Private owner previews emit `noindex,nofollow`; private metadata is never exposed to anonymous users.
- `GET /public_profiles/:slug` provides server-rendered crawler HTML for public profiles. It mirrors the weather-share approach and returns 404 for private profiles.
- The interactive SPA route remains `/profiles/:slug`.

## Caching

- Successful anonymous public API responses: `public, max-age=60, stale-while-revalidate=30`, `Vary: Accept`.
- Owner/personalized responses: `private, no-store`.
- Crawler HTML: `public, max-age=300, stale-while-revalidate=60`.
- Private media is never publicly cached; no permanent signed blob URLs are returned.

## Abuse controls

Rack::Attack adds 60 public reads/min/IP, 30 owner writes/min/identity, and 10 media uploads/min/identity. Existing health/webhook safelists remain.

## Runtime switch

`AppSetting.public_profiles_enabled?` is a public-read kill switch visible in configuration defaults. It defaults to true for compatibility; set `public_profiles_enabled` to false before a dark deployment. Owner management remains available when public reads are disabled.

## Logging and accessibility

Profile free-text/privacy fields are filtered from parameter logs. Tabs support keyboard navigation, the editor traps/restores focus, the lightbox supports Escape, images have alternative text, and dynamic tab content uses polite live announcements.

## Verification

Targeted tests cover cache headers, crawler/private behavior, the runtime switch, and frontend keyboard/ARIA behavior. Production rollout still requires a manual screen-reader/axe pass and proxy verification for crawler HTML.
