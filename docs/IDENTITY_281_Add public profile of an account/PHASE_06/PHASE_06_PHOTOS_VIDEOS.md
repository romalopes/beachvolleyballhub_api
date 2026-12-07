# Phase 6 — Photos and Videos Galleries

## Goal
Add public media galleries (photos and videos) to the public profile page with owner media management.

## Backend Changes

### Models

#### AccountProfile (`app/models/account_profile.rb`)
- Added `has_many_attached :photos` with variants (thumb 200x200, medium 600x600, large 1200x1200)
- Added `public_photos` method filtering by metadata visibility
- Added `public_videos` method filtering by published_and_shared status

#### Account (`app/models/account.rb`)
- Added `has_many :videos, through: :user` association

#### User (`app/models/user.rb`)
- Added `has_many :videos, class_name: "Video", foreign_key: :created_by_id`

### Controller
The `PublicProfilesController` already has endpoints for:
- `GET /profiles/:slug/photos` - Returns public photos
- `GET /profiles/:slug/videos` - Returns public videos

Owner endpoints:
- `POST/DELETE /me/public_profile/avatar` - Avatar upload/remove
- `POST/DELETE /me/public_profile/cover_image` - Cover image upload/remove

### ActiveStorage Configuration
Photos use variants:
- thumb: 200x200
- medium: 600x600
- large: 1200x1200

### Visibility
Photos are filtered by metadata `visibility` field (public/private). Videos are filtered by `published_and_shared` status.

## Frontend Changes

### Components
- `PhotoGallery.tsx` - Responsive grid with lightbox, lazy loading
- `VideoGallery.tsx` - Reuses VideoCard/VideoPlayer components

### Pages
- `PublicProfile.tsx` - Renders PhotoGallery and VideoGallery components in tabs

### API Client
- `publicProfile(slug)` - Fetches profile with photos/videos
- `myPublicProfile()` - Owner's profile with all media

## API Endpoints

### Public
- `GET /profiles/:slug/photos` - Returns array of public photos with URLs
- `GET /profiles/:slug/videos` - Returns array of public videos with embed URLs

### Owner
- `POST/DELETE /me/public_profile/avatar` - Avatar upload/remove
- `POST/DELETE /me/public_profile/cover_image` - Cover image upload/remove
- Future: `POST/DELETE /me/public_profile/photos` - Gallery photos management

## Migration
No new migrations needed - uses existing ActiveStorage tables.

## Testing
- Backend model tests pass
- Frontend build successful
- ActiveStorage integration verified

## Future Enhancements
- Owner photo/video CRUD UI in PublicProfileEditor
- Video upload support (currently only URL-based)
- Album/categorization support
- Media moderation queue