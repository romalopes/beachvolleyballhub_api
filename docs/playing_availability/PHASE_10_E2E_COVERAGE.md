# PHASE 10 — Playwright E2E coverage for the feature

**Feature:** Weekly Playing Availability Timetable (BVBH)
**Status:** Complete. 5/5 Chromium E2E tests pass in ~5s (`npx playwright test e2e/playing-availability.spec.ts`).
**Origin:** PHASE_5 §6 ("Playwright E2E was not extended — the harness requires a seeded backend session") and PHASE_7 §7.

## 1. Approach: mocked-API E2E

The existing harness (`smoke`/`responsive`/`focus` specs) drives the **real Rails API** through the Vite proxy and needs a seeded backend + test-access password. That is exactly why the feature had no E2E. This phase adds a spec that **route-mocks every `/api/v1/**` call** (`page.route`), exercising the real SPA in real Chromium against the feature's documented contract (`PHASE_2 §4`) with **no backend required** — the Vite dev server is all the harness needs (`webServer` starts it).

- Mocked endpoints: `GET /me` (session), `GET/PUT /playing_schedules/1/availability` (weekly replace echo), the group schedule list, `GET ?week=…` (including the previous-week payload for the copy action), and a `[]` catch-all so the app shell stays quiet.
- The browser clock is stubbed via `addInitScript`: only the no-arg `new Date()` and `Date.now()` return noon UTC on the fixture week's Monday, so the page's `mondayOf()` resolves to the fixture week regardless of runner timezone/real date. Constructing `new Date(args)` stays real — freezing every `Date` (Playwright's `clock.setFixedTime`) broke in-flight fetches and was replaced.

## 2. Journeys covered (what jsdom cannot prove)

1. Schedule list + weekly grid render from the API payload (day columns, participants counter, week label).
2. **Real mouse drag-painting** across two cells, then one batched `PUT /availability` — asserting the **exact request body** (`week`, both `slot_date`/`starts_at` pairs) and the grid re-rendering from the echo.
3. Full schedule: banner text (non-participant variant) + grid disabled + save control absent.
4. **Real media query**: 390×844 viewport switches to the per-day timetable (tablist, day switching).
5. Copy last week: pre-selection painted from the previous week's pattern, then saved.

## 3. Defects the E2E run caught (and fixes)

1. **Pending selections were invisible** (`src/pages/PlayingAvailabilityPage.tsx`): the grid received raw `payload.slots`, so its `aria-pressed` state only updated **after** the save round-trip — clicks/copy updated the selection `Set` but the user saw nothing. Phase 5's component tests missed it because `WeeklyTimetableGrid` was tested in isolation with its own stateful harness. Fix: the page now paints `payload.slots` with `mine: selection.has(slotKey(slot))` (`paintedSlots`), which also makes the grid's differs-check operate on the pending state, exactly as the unit-test harness modelled.
2. **`mondayOf`/`shiftWeek` UTC skew** (same file): local `getDate()`/`getDay()` mixed with `toISOString()` shifted the computed Monday a day off for UTC+ timezones (e.g. a Sydney Monday morning produced the previous week's URL). The API normalised it, so the page self-corrected after load — but the initial week could be wrong. Fix: local calendar arithmetic with a local `YYYY-MM-DD` formatter.

## 4. Verification executed

```
npx playwright test e2e/playing-availability.spec.ts   # 6 passed (5.2s)
npx tsc -b                                             # clean
```

## 5. Files

Created: `e2e/playing-availability.spec.ts`.
Changed: `src/pages/PlayingAvailabilityPage.tsx` (defect fixes above).
Note: the real-backend manual checklist (PHASE_7 §5) remains the source of truth for signed-in, seeded-data journeys (member 2 blocking, cap raise/lower).

## 6. Post-delivery defect report (user): "Next week → does nothing"

**Report:** on `/organisations/9/availability`, clicking *Next week →* (and, equivalently, *Previous week* / *This week*) left the same week rendered. The user's organisation had a schedule with `starts_on = Tue 2026-12-29`; the page was showing its first week ("28 Dec – 3 Jan", Previous disabled by the first-week clamp).

**Root cause:** the browser was still running the **pre-Phase-10 bundle** (HEAD commit "playing availability - part 1"; the fix is in the working tree). The old `shiftWeek` computed targets with `toISOString().slice(0, 10)`, which for a UTC+ timezone shifts local-midnight arithmetic back a day: Next from Mon 28 Dec produced **Sunday "2027-01-03"**, not "2027-01-04". The API's `normalized_week_start` (correctly) snaps any requested date to its week's Monday, so the Sunday request resolved right back to **Mon 28 Dec** — the response was byte-identical to what was already on screen. All three navigation buttons therefore appeared dead. The same arithmetic made *This week* produce a Sunday ("2026-12-20" → snapped to the first week).

**Fix status:** the underlying `mondayOf`/`shiftWeek` local-calendar fix had already landed in Phase 10 (§3); no product code change was needed. Hardening added here:

- The E2E mock now mimics the API's **Monday snapping** (it previously echoed any requested week back verbatim, which is why the original suite could not catch this class of defect).
- New regression journey `navigates weeks and always requests the target week's Monday`: Next → label "Jan 12" **and** the request carried `?week=2026-01-12` (a Monday); Previous and This week assert the same. Against the old bundle this test fails; against the current tree it passes.
- Verification: `npx playwright test e2e/playing-availability.spec.ts` — 6 passed (4.9s).

**Operator action:** reload the SPA tab (hard reload) or restart `npm run dev` so the served bundle includes the Phase 10 fix — the code in the working tree is correct.

## 7. Post-delivery defect fix (this session): read-only `prototype` in the spec file

**Report:** `e2e/playing-availability.spec.ts:180: ts(2540) Cannot assign to 'prototype' because it is a read-only property` — `tsc -b` failed on the spec after adding the fake `Date` shim.

**Root cause:** `FakeDate.prototype = RealDate.prototype;` assigns to `Function.prototype`, which lib.es5 marks `readonly` (TypeScript 6). TypeScript 6's lib enforces this statically where older versions did not.

**Fix:** removed the assignment. `FakeDate` returns a *real* `Date` from every branch (`new RealDate(FIXED)` when called with no args, `new RealDate(...args)` otherwise), so every instance already carries `Date.prototype` — the assignment was cosmetic, not functional. `tsc -b` clean, ESLint clean, E2E 6/6 (5.2s).

**Lesson:** `Function.prototype` is `readonly` in modern lib definitions; a fake constructor that fully controls its own `new` path does not need to touch `.prototype` at all.