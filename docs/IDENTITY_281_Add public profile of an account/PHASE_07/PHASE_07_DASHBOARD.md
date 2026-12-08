# Phase 7 — Sports dashboard

## Delivered

`PublicProfileDashboard` aggregates the exact entries returned by player/coach portfolio methods. It does not maintain a separate visibility query.

Response includes:

- role presence and role-specific summaries;
- total, official and self-reported counts;
- counts by kind/source;
- activity by visible year and earliest/latest year;
- upcoming visible records;
- official skill level, score and source name from `PlayerProfile.official_skill_level*`;
- public account-location count.

`AccountProfile#dashboard_summary` delegates to the same service for compatibility.

## Frontend

`PublicProfileDashboard.tsx` renders stat cards, provenance totals, kind counts, accessible year bars and skill-level source labels. Empty role blocks are omitted. There is no redundant role selector and no chart library dependency.

## Privacy and reconciliation

Hidden records cannot affect totals, charts, skill lists or date ranges. Official and self-reported counts remain separate. Dashboard counts are tested against the visible portfolio arrays.

## Verification

- `AccountProfileTest#dashboard_totals_reconcile_with_visible_portfolio_records`
- `src/components/profile/PublicProfileDashboard.test.tsx`
