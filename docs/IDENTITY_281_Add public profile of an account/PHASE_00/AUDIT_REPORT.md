# Phase 0 — Audit Report: Slug Hardening & Account Profile Foundations

## Objective
Verify the technical state of the repositories before implementing any new feature code.

## Slug State (Before Phase 0)
- accounts.slug: column exists with unique index, but 6 accounts had NULL slugs in dev DB.
- player_profiles.slug: column exists, 15 of 15 had NULL slugs before backfill.
- coach_profiles.slug: column exists, 4 of 4 had NULL slugs before backfill.
- organisations.slug: column exists, unique index exists (CONCURRENTLY).
- tournaments.slug: column existed but was NULL for all rows.
- training_sessions.slug: column existed but was NULL for all rows.

## Changes Implemented

### Migration 20261201000000_backfill_slugs.rb
- Backfilled accounts.slug from full_name (via contact_detail.full_name), truncated to 60 chars, uniqueness ensured with -2/-3 suffixes.
- Backfilled player_profiles.slug from display_name, 60-char cap.
- Backfilled coach_profiles.slug from display_name, 60-char cap.
- Ensured organisations.slug had a unique concurrent index.
- Backfilled tournaments.slug from name.
- Backfilled training_sessions.slug from title.
- Verified zero duplicate slugs across all model types.

### Migration 20261202000000_create_account_profiles.rb
- Created account_profiles table with columns: profile_visibility, section_visibility (jsonb), display_name, bio, nationality, languages, years_experience, website.
- Added check constraint: profile_visibility IN ('public','private').
- Added has_one :account_profile, dependent: destroy to Account.

### Model app/models/concerns/sluggable.rb
- Added validate_slug_format callback: rejects non-lowercase-alphanumeric-hyphen format.
- Added reserved_slugs class method + reserved_slug? check.
- Preserved existing generate_slug_on_create, truncate_slug, ensure_slug_uniqueness.

### Model app/models/account_profile.rb (new)
- New model holding the public identity of an Account.
- VISIBILITIES = %w[public private] – no friends level in v1.
- SECTION_KEYS and SECTION_VISIBILITIES for per-section control.
- has_one_attached avatar + has_one_attached cover_image (ActiveStorage → R2).
- as_public_json serialization method.

### Model app/models/account.rb (modified)
- Added has_one :account_profile, dependent: :destroy.

## Acceptance Criteria (Phase 0)
- [x] Zero NULL accounts.slug after backfill (6/6 accounts have slugs).
- [x] Zero NULL player_profiles.slug after backfill (15/15 have slugs).
- [x] Zero NULL coach_profiles.slug after backfill (4/4 have slugs).
- [x] No duplicate slugs across any model type.
- [x] AccountProfile model created with correct validations.
- [x] Account#account_profile association added.
- [x] Slug format validation added to Sluggable concern.
- [x] App boots successfully with all new code.

## Risks & Notes
- The backfill migration uses update_columns which skips callbacks/validations – this is intentional for performance on existing rows, but newly created records will use the before_create callback.
- Reserved slugs list is currently empty; populate as custom slugs are introduced in later phases.
- libvips not installed on the dev machine – avatar/crop variants will fall back to the original blob until a service URL is available.