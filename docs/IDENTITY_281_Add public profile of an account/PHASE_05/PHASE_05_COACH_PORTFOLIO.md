# Phase 5 — Coach portfolio

## Delivered

Coach portfolio responses merge self-reported coaching history with official read-only projections:

- tournament participations whose role is `coach`;
- `PlayerCoach` coaching periods;
- published assessment sessions explicitly marked `public`.

Coach entries support experience, qualifications, achievements, organisations, teams and partnerships through the shared `ProfileHistoryEntry` model. Official records remain read-only.

## Players-coached privacy

A coached player's name and profile ID are disclosed only when that player's own `AccountProfile` is public. Otherwise the coaching period remains visible as `Coached player`, with no player ID. Draft/withdrawn and non-public assessment sessions are excluded.

## Main files

- `PublicProfileOfficialRecords#official_coaching_relationships`
- `PublicProfileOfficialRecords#official_coaching_sessions`
- `AccountProfile#coach_portfolio`
- `PortfolioTimeline` and `ProfileHistoryManager` on the frontend

## Verification

`AccountProfileTest` verifies both sides of player-name disclosure. Dashboard counts use the same filtered coach entries, so hidden coaching data does not affect totals or charts.
