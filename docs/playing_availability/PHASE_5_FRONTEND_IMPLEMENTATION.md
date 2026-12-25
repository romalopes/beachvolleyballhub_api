# PHASE 5 — Frontend Implementation

**Feature:** Weekly Playing Availability Timetable (BVBH)
**Status:** Complete. Full suite green: 1,584 tests / 181 files; `tsc -b` clean; ESLint clean on all new/changed files; production build succeeds (with one pre-existing-borderline PWA config raised, §5).

## 1. Delivered

- **API client** (`src/api.ts`, appended section): typed interfaces (`PlayingScheduleSummary`, `PlayingScheduleSlot`, `PlayingScheduleWeekPayload`, `PlayingScheduleInput`) and `playingAvailabilityApi` with `listForGroup`, `listForOrganisation`, `createForGroup`, `createForOrganisation`, `week`, `update`, `close`, `reopen`, `setAvailability` (PUT, idempotent weekly replace), `withdrawAvailability` (DELETE). Reuses the existing `fetchAPI`/`postJSON` helpers and error contract.
- **`src/components/playingAvailability/`**
  - `WeeklyTimetableGrid.tsx` — the primary interface: days as columns (Monday-first), slot rows by local `time_label`; `role="grid"`/`gridcell` buttons with `aria-pressed`, accessible names ("Monday 5 January, 07:00 — 3 available"), `title` hover list of available names; count text never colour-only; `--ocean-*`/`--sand-*`/`--slate-*` tokens honour both themes.
  - `ScheduleFullBanner.tsx` — the schedule-full experience; distinguishes non-participants (place freed on withdrawal / cap raised) from existing participants (keep editing).
  - `PlayingScheduleForm.tsx` — owner shown from the route; title, first week (Monday), slot length (15/30/60/120), day window, optional max-participants (blank = unlimited).
  - `playing-availability.css` + `slotKey.ts` (stable `slot_date|starts_at` selection key).
- **`src/pages/PlayingAvailabilityPage.tsx`** — schedule list with participant counts, creation flow, week navigation (previous/next/this-week, clamped server-side), selection set, one batched save (`PUT`), withdraw, close/reopen for managers. Full/closed/lost-race states render the **server's** messages and refresh the grid after a rejection.
- **Routes** (`src/App.tsx`): `/groups/:orgSlugGroupSlug/availability` and `/organisations/:id/availability`, inside `AuthenticatedRoute`; entry links added to `GroupDetail` and `OrganisationDetail` headers.
- **Tests** (Vitest + RTL, colocated): `WeeklyTimetableGrid.test.tsx` (4), `ScheduleFullBanner.test.tsx` (4), `PlayingScheduleForm.test.tsx` (3) — 11 tests.

## 2. Backend contract refinement

The weekly payload now also ships `time_label`/`end_label` per slot, computed server-side in the schedule's timezone — the client renders labels and never re-derives times across DST (as specified in Phase 2 §6). Backend controller tests re-run green after this change.

## 3. States implemented

Loading; empty (no schedules yet + create CTA); saving/saved ("Availability saved."); save-failed (server message + grid refresh); closed (banner + read-only); full (banner, read-only for non-participants); lost last-place race (server "Schedule is full…" + refresh); withdrawal confirmation; not-signed-in; API/network failure. Per Phase 1 §8 the minor wording was chosen during implementation and recorded here: banner texts as in `ScheduleFullBanner`, counter shown in the toolbar as "x / y participants · Open".

## 4. Verification actually executed

```
npx tsc -b                       # clean
npx eslint <new/changed files>   # clean after refactors (§5)
npm run test                     # 181 files, 1584 tests, all pass
npm run build                    # ✓ built; precache 31 entries (3672 KiB)
```

## 5. Deviations and fixes made during implementation

1. **PWA precache ceiling:** the first `npm run build` with the feature failed in `vite-plugin-pwa` because the single-file bundle (previously just under the workbox 2 MiB default) crossed it (2.1 MB). Verified pre-existing-borderline by building the stashed pristine tree (passes only because it is marginally smaller). Fix: `workbox.maximumFileSizeToCacheInBytes: 4 MiB` in `vite.config.ts` with an explanatory comment. Bundle-splitting remains a pre-existing, out-of-scope improvement.
2. **React hooks lint (`react-hooks/set-state-in-effect`):** the page's data loading was restructured to the repo's established promise-chain pattern (`.then/.catch/.finally`, `setState` only in async callbacks) — matching `GroupDetail.tsx`.
3. **`slotKey` moved** to its own module to satisfy `react-refresh/only-export-components`.
4. `LoadingState` takes no props; used accordingly.

## 6. Known limitations

- Range (drag) selection across cells is not implemented in this pass — tap/click multi-select is complete; range select remains a Phase 7-deferred enhancement (matches Phase 1's "where cleanly implementable").
- Playwright E2E was not extended (the harness requires a seeded backend session); component-level tests cover the interactions instead.
- The grid is horizontally scrollable on mobile (touch targets ≥ 44px); the alternative per-day mode from Phase 1 is deferred with the same rationale.

## 7. Files created or changed

Created: `src/components/playingAvailability/{WeeklyTimetableGrid,ScheduleFullBanner,PlayingScheduleForm}.tsx` (+ 3 test files), `playing-availability.css`, `slotKey.ts`, `src/pages/PlayingAvailabilityPage.tsx`.
Changed: `src/api.ts`, `src/App.tsx`, `src/pages/GroupDetail.tsx`, `src/pages/OrganisationDetail.tsx`, `vite.config.ts`.
