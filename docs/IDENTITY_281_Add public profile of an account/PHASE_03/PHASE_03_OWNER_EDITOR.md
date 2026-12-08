# Phase 3 — Owner editor, privacy and preview

## Delivered

The existing Identity page contains the public-profile manager at `/identity#public-profile`; no duplicate `/my/*` navigation was introduced.

The editor has four independent panels:

1. **Profile** — display name, bio, nationality, languages, experience and website.
2. **Privacy** — public/private profile and per-section switches, including explicit official-training opt-in.
3. **Portfolio** — create, edit and delete self-reported history for an owned player/coach profile.
4. **Media** — avatar/cover upload and removal, photo ordering/feature/privacy, and video-reference management.

The dialog supports Escape, focus trapping and focus restoration. Preview uses the public-view payload and never exposes another account's private data.

## API

- `GET/PATCH /api/v1/me/public_profile`
- `GET /api/v1/me/public_profile/preview`
- `POST/DELETE /api/v1/me/public_profile/avatar`
- `POST/DELETE /api/v1/me/public_profile/cover_image`
- CRUD under `/history_entries`, `/photos`, and `/videos`

## Verification

Backend request tests cover saving, string-keyed section visibility, invalid `friends` values, owner history CRUD and cross-account denial. The frontend production build verifies all editor panels and API contracts.
