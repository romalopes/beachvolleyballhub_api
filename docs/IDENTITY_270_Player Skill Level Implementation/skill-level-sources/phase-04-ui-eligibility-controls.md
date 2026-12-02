# Phase 4 — UI: Eligibility Controls

**Status:** ✅ Complete
**Parent plan:** `../beachvolleyballhub_skill_level_calculation_sources_plan_V4.md`
**Depends on:** Phases 1–3 complete (columns, catalogue, enforcement, tests)

## Goal

Give authors an explicit, discoverable way to opt a source into skill-level
calculation, and give everyone else a truthful read-only view of that choice —
without ever implying that toggling eligibility calculates anything.

## Decisions

1. **Checkbox wording states the fact, not the action.** Every control says
   eligibility "only makes the source selectable" and "does not calculate
   anything now", because the checkbox sits beside real actions and could
   otherwise read as a calculation trigger (V4 §5.1/§5.2, §8.2).
2. **New `SkillLevelSourceToggle` component instead of inline checkboxes on the
   detail pages.** Two pages need the same behavior (persist via the flag-only
   PATCH, controlled-checkbox revert on failure, author/oversight gating); one
   component keeps them identical. Built on plain HTML + lucide icons —
   `@/components/ui/form` does not exist in this codebase.
3. **Defaults stay `false` everywhere.** Create-form state initializes the
   checkbox unchecked, matching the server-side column default; the backend
   never backfills to `true` (Phase 1 product decision).
4. **The withdrawn-source toggle is hidden, not disabled.** A withdrawn source
   can never be selected again, so an inert control would only invite clicks the
   server would refuse.
5. **`canCalculateSkillLevel` account-owner fix included.** The doc comment
   always said the account owner may calculate, but the code omitted the
   account clause — a coach-less player whose own account owns the profile saw
   a disabled button the API would have allowed (`players_controller`
   authorizes `:show?`). The fix adds
   `profile.account?.id != null && profile.account.id === user.account_id`:
   the explicit null guard matters, because the sibling `canEditProfile`
   carries the same clause unguarded (`profile.account?.id ===
   user.account_id`), and `undefined === undefined` would grant permission to
   any account-less user on any account-less profile — which is exactly why
   `people.test.ts` "allows curators/admins and the recording user to edit a
   profile" fails on untouched `main` (pre-existing failure, out of scope for
   this feature; `canEditProfile` itself was left as-is).

## Changes

### 1. Types (`src/api.ts`)

- `AssessmentSession`: + `eligible_for_skill_level_calculation: boolean`
- `AssessmentSessionInput`: + optional flag (fixes the
  `AssessmentSessions.tsx:638` `Property … does not exist` error)
- `RankingConsolidation`: + flag
- `RankingConsolidationInput`: + optional flag
- `SkillLevelSources` rows (both arrays): + `score: number | null`,
  `preview_level: string | null` (server-computed; no TS level mapping)
- `updateRankingConsolidation` payload widened to
  `Partial<Pick<… "name" | "notes" | "eligible_for_skill_level_calculation">>` so
  the detail-page toggle compiles (drafts also keep their normal path)

### 2. New `src/components/skillLevel/SkillLevelSourceToggle.tsx`

Controlled checkbox (`<input type="checkbox">`) + helper text + saving state +
error display. Contract: `onToggle(eligible): Promise<void>`; a rejection
leaves the checkbox on the persisted value and surfaces the message inline
(role `alert`). Props carry `sourceType`/`sourceId` only for the
`data-testid` (`skill-level-eligible-{type}-{id}`) and `aria-describedby`
wiring — no dead props (`react/no-unused-prop-types`-style errors resolved).

### 3. `AssessmentSessions.tsx` wizard step 2 (already present, now compiling)

Checkbox reads `formData.eligible_for_skill_level_calculation ?? false` and is
sent with the create payload.

### 4. `RankingConsolidations.tsx` create modal (+1 field)

Checkbox after Notes with V4 §5.2 helper text; `formData` initializes the flag
`false` so the box starts unchecked.

### 5. `AssessmentSessionDetail.tsx` (+ toggle)

- `handleToggleEligibility` PATCHes
  `{ eligible_for_skill_level_calculation }` — alone, exactly the shape the
  server's eligibility-only exception accepts on a published session (a draft
  takes the normal path).
- `canToggleEligibility = isOversight || ownCoachIds.includes(session.coach_profile_id)`
  (`user.coach_profile_ids ?? [user.coach_profile_id]`, same as
  `canEditAssessment`).
- Rendered after `</PageHeader>`, hidden when withdrawn, disabled with reason
  `"Only the session's coach or a curator/admin can change this."` otherwise.

### 6. `RankingConsolidationDetail.tsx` (+ toggle)

Same shape via the page's existing `runAction` helper (so busy/error display
matches the page), gated on
`isOversight || consolidation.created_by_id === user?.id`.

### 7. `src/utils/people.ts`

`canCalculateSkillLevel` gains the missing account-owner clause.

## Acceptance criteria (all met)

- ✓ Create forms for both source types expose the opt-in; it defaults off
- ✓ Detail pages show the persisted value and toggle it via the flag-only PATCH
- ✓ Toggling never calculates — helper text says so beside each control
- ✓ Only author/oversight get an enabled control; others see the reason
- ✓ Failure reverts the checkbox and shows the error inline
- ✓ `npx tsc --noEmit` clean; eslint clean on touched files (0 errors)

## Files changed

| File | Purpose |
|------|---------|
| `src/api.ts` | eligibility + score/preview typings, widened update payload |
| `src/components/skillLevel/SkillLevelSourceToggle.tsx` | new toggle component (rewritten; replaces the `@/components/ui/form` + `Warning` version) |
| `src/components/skillLevel/SkillLevelSourceToggle.test.tsx` | 3 tests: persist, revert-on-failure, disabled-with-reason |
| `src/pages/AssessmentSessions.tsx` | (checkbox already present) now type-checks |
| `src/pages/RankingConsolidations.tsx` | create-modal checkbox + false default |
| `src/pages/AssessmentSessionDetail.tsx` | detail-page toggle + `canToggleEligibility` |
| `src/pages/RankingConsolidationDetail.tsx` | detail-page toggle via `runAction` |
| `src/utils/people.ts` | account-owner clause in `canCalculateSkillLevel` |

## Next phase (Phase 5)

See `phase-05-ui-calculation-flow.md` for the player-profile calculation UI
that consumes the `score`/`preview_level` rows typed here.
