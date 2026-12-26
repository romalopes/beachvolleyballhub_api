# PHASE 9 — Copy previous week's availability

**Feature:** Weekly Playing Availability Timetable (BVBH)
**Status:** Complete. Copy action implemented on the page, pattern-matching module unit-tested (5 tests), suite green, `tsc`/ESLint clean.
**Origin:** Plan §14.1 ("Recurring weekly availability — for example, every Tuesday from 18:00 to 20:00") and PHASE_7 §7. The plan explicitly forbids speculative infrastructure for §14 items, so this phase delivers the **pragmatic v1**: a UX affordance, not a stored recurring rule.

## 1. Design decision

Availability is stored per week (`(slot_date, starts_at)` rows); a true recurring engine would add a pattern entity, week expansion on read, and conflict rules — exactly the speculative infrastructure §14 forbids. The v1 instead makes the common workflow one click: **"Copy last week"** pre-fills the current week's selection with last week's own pattern; the member reviews and saves through the existing idempotent weekly replace. Nothing is written by the copy itself, and the API contract is unchanged.

## 2. Delivered

- **`src/components/playingAvailability/copyPreviousWeek.ts`** — `mapPreviousWeekToCurrent(previousWeekSlots, currentWeekSlots)`:
  - Matches **per weekday + local `time_label`** (`weekday|time_label` key). Never by UTC instant: instants shift across DST while the weekly pattern does not.
  - Weekday-scoped: a Monday 18:00 marking never leaks onto Wednesday 18:00.
  - DST-skipped slots (a local time absent from the target week) are dropped naturally — no counterpart, no selection.
  - Only the caller's own `mine` slots form the pattern; other members' counts are irrelevant.
- **`PlayingAvailabilityPage`**:
  - `copyPreviousWeek()` — fetches the previous week's payload (`shiftWeek(week.start, -1)`), maps it onto the current slots, sets the selection, and shows a notice ("Copied last week's availability — review it and save."). Empty pattern → "Last week had no availability to copy."; API failure → the standard error banner. Shares the `saving` gate with the other toolbar actions.
  - The button renders only when the previous week is inside the schedule's horizon (`week.start > starts_on`) and only while the toolbar is editable (not read-only, not full-for-non-participants).
- **Tests** (`copyPreviousWeek.test.ts`, 5): same weekday+time copy; ignores unmarked slots; weekday scoping; DST-skip drop; empty pattern.

## 3. Deliberate limitations (recorded)

- One week back only — no "apply to all future weeks" loop (it would fire N PUTs and fight the API's weekly-replace model).
- No stored pattern, no backend change, no migration. If a real recurring engine is ever approved, this module's weekday+label matcher is the natural core of it.

## 4. Verification executed

```
npx vitest run src/components/playingAvailability   # 4 files, 23 tests pass
npx tsc -b                                           # clean
npx eslint <page, module, tests, hook>               # clean
```

## 5. Files

Created: `src/components/playingAvailability/copyPreviousWeek.ts`, `copyPreviousWeek.test.ts`.
Changed: `src/pages/PlayingAvailabilityPage.tsx` (action + button + import).