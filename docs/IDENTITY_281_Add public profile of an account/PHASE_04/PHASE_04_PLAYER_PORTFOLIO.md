# Phase 4 — Player portfolio and official-record projections

## Delivered

`ProfileHistoryEntry` stores owner-managed, self-reported player or coach history. Entries have a kind, dates, result, notes and public/private visibility. Official rows are never copied into this table.

Player portfolio responses merge:

- public self-reported entries (all entries for an authorized owner);
- `TournamentParticipation` rows for active/archived tournaments with role `player`;
- `TrainingSessionParticipant` projections only when `section_visibility["training"] == "public"`.

Each item contains `source: "official"` or `"self_reported"`. Official tournament data has no invented result/partner fields. Multiple role profiles remain identifiable through profile IDs/names; merged profiles are excluded.

## Privacy

- Private entries never appear for anonymous/stranger viewers.
- A private player section returns no entries and its endpoint returns 404.
- Training history requires an explicit opt-in; making the whole profile public does not publish attendance automatically.
- Coaching/tournament data is read as a projection, never duplicated.

## Main files

- `app/models/profile_history_entry.rb`
- `app/models/concerns/public_profile_official_records.rb`
- `app/controllers/api/v1/profile_history_entries_controller.rb`
- `src/components/profile/PortfolioTimeline.tsx`
- `src/components/profile/ProfileHistoryManager.tsx`

## Verification

`test/models/account_profile_test.rb` covers entry/section visibility, official projections, training opt-in and dashboard reconciliation. Controller tests cover owner CRUD and provenance.
