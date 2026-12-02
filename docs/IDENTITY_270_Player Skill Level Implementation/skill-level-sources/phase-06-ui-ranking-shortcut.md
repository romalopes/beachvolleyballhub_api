# Phase 6 — UI: Ranking Shortcut

**Status:** ✅ Complete
**Parent plan:** `../beachvolleyballhub_skill_level_calculation_sources_plan_V4.md`
**Depends on:** Phase 5 complete (the page the shortcut deep-links into)

## Goal

Cut one navigation off the common path: from a session's ranking table,
jump a player straight to their calculate page with that session preselected.

## Decisions

1. **Optional slot, not a baked-in link.** `SessionRankingTable` takes an
   optional `rowAction?: (row) => ReactNode` and renders the extra `<th>`/`<td>`
   only when provided — drafts, ineligible sessions, and every other current or
   future consumer keep the untouched plain table.
2. **Visibility rule mirrors the server exactly.** The link is passed only when
   `session.status === "published" && session.eligible_for_skill_level_calculation`
   — the same two conditions `skill_level_sources` and
   `PlayerSkillLevelInference#validate_source!` require, so an offered link can
   never be refused. Score completeness is implied by ranking membership.
3. **No new page or route; reuses Phase 5 entirely.** The link is a plain
   `Link` to `/players/{id}/calculate-skill-level?source=AssessmentSession:{session.id}`,
   and the catalogue on that page remains the source of truth.

## Changes

### `src/components/assessments/SessionRankingTable.tsx`

- `rowAction` prop + conditional action column on the ranked table only
  (incomplete/excluded sections untouched).

### `src/components/assessments/SessionRankingTable.test.tsx` (+1 describe)

- renders one action per ranked row with the row's player id
- renders no action column without a `rowAction`

### `src/pages/AssessmentSessionDetail.tsx`

- passes the `Calculate level` link when published + eligible, `undefined`
  otherwise.

## Acceptance criteria (all met)

- ✓ Published + eligible session: every ranked row gets a working deep link
- ✓ Draft / ineligible / withdrawn session: table unchanged, no link
- ✓ 2 new tests green; `tsc` + `eslint` clean

## Next phase (Phase 7)

See `phase-07-verification-and-release.md` for the full verification matrix.
