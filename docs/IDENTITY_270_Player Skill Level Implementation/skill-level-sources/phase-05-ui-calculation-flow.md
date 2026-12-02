# Phase 5 — UI: Calculation Flow

**Status:** ✅ Complete
**Parent plan:** `../beachvolleyballhub_skill_level_calculation_sources_plan_V4.md`
**Depends on:** Phases 1–4 complete (columns, catalogue, enforcement, controls)

## Goal

Turn the server-provided source catalogue into a calculation flow that shows
what the server will do *before* the user commits — without ever letting the
browser invent a score or level.

## Decisions

1. **No TypeScript score→level mapping.** `SkillLevelSources` rows carry
   server-resolved `score` and `preview_level`; the page only displays them
   (the Phase 4 api.ts typing). Client-side inference would drift from the
   server resolver — V4 §10.1.
2. **Selection stays a dropdown, not a radio group.** The pre-existing page
   already used a grouped `<select>`; replacing it with radios would restyle
   the whole flow for no functional gain. The requirement (grouped sessions vs
   consolidations, title/date/season, server score, preview, confirm, refresh)
   is met in place.
3. **`?source=Type:id` deep link is opt-in and self-validating.** The link is
   resolved with `useMemo` into an *effective* selection: it stands until the
   user touches the control, and it is ignored unless the (already-authorized)
   source is actually in the loaded catalogue — so a stale link degrades to no
   selection, never to a refused calculation. Implemented with
   `useSearchParams` + a `selectionTouched` flag rather than a
   set-state-in-an-effect (which `react-hooks` lint forbids).
4. **Two-step confirm preserved:** pick → preview line → explicit
   "Calculate Skill Level" → result card + refreshed player.

## Changes

### `src/pages/CalculateSkillLevelPage.tsx`

- `SourceChoice` gains `score` + `previewLevel`, mapped from the API rows.
- New preview line (`data-testid="source-preview"`, `field-hint` class):
  `Server score for this player: X — level it would record: Y. The level is
  derived on the server; the selection here never supplies a score.` (No-score
  sources get the honest "server has no score" variant.)
- New `linkedSelection` memo + `effectiveSelection = selection ||
  linkedSelection || ""`; `selected` is parsed from `effectiveSelection`
  (dependency-array lint fixed: `[effectiveSelection]`).

### `src/pages/CalculateSkillLevelPage.test.tsx` (new, 3 tests)

- shows the server score + preview level for the selected source
- preselects the source named by `?source=AssessmentSession:5`
- calculates through the server (`calculateSkillLevel(12, type, id)`) and shows
  the result card

### Scope note (verified, not implemented — by design)

`PlayerDetail.tsx` already links to the calculate page behind
`canCalculateSkillLevel` (fixed in Phase 4); no new page, no route change.

## Acceptance criteria (all met)

- ✓ Grouped source list with title + context, showing server score and server
  preview level per source
- ✓ Explicit two-step confirm; loading/empty/error/success states preserved
- ✓ `?source=` preselection works and degrades gracefully
- ✓ No client-supplied score anywhere in the flow
- ✓ 3 new tests green; `tsc` + `eslint` clean

## Next phase (Phase 6)

See `phase-06-ui-ranking-shortcut.md` for the per-row shortcut that deep-links
into this page.
