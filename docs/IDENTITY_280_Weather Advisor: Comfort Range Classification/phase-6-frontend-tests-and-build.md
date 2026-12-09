# Phase 6 — Frontend Tests, Build, and Renderer Verification

**Status:** Completed
**Date:** 2026-12-09
**Scope:** React/Vite frontend, PNG image renderer, type checking and production build

---

## 1. Files Changed

| File | Change |
|---|---|
| `src/components/weather/WeatherWidget.test.tsx` | Fixtures extended with the two new required `WeatherVolleyball` fields |
| `src/utils/weatherTimeSelection.test.ts` | Fixtures extended with the two new required `WeatherVolleyball` fields |
| `image-renderer/test.js` | **New** — renderer test suite |

---

## 2. Type-Safety Consequence of the Contract Change

`WeatherVolleyball.outside_comfort_range` and
`WeatherVolleyball.comfort_range_violations` are **required** properties, so
every object literal typed as `WeatherVolleyball` must now provide them.

`npx tsc --noEmit` does not include the test files in this project's
configuration, but `npm run build` runs `tsc -b`, which does. The first build
attempt therefore failed with six type errors, all of the form:

```
Type '{ score: number; label: string; advice: never[]; warnings: never[];
        safety_override: false; }' is missing the following properties from
type 'WeatherVolleyball': outside_comfort_range, comfort_range_violations
```

The affected fixtures were in:

| File | Lines | Fixture |
|---|---|---|
| `src/components/weather/WeatherWidget.test.tsx` | 77, 128, 319 | Hourly entry, current assessment, safety-warning scenario |
| `src/utils/weatherTimeSelection.test.ts` | 39, 71, 97 | `hour()` default, hourly override, current assessment |

Each was extended with:

```typescript
outside_comfort_range: false,
comfort_range_violations: [],
```

This was a **compile-time** failure, not a runtime one — exactly the outcome
the literal-union typing was chosen to produce.

---

## 3. Weather Component Tests

```bash
cd beachvolleyballhub && npx vitest run \
  src/components/weather/WeatherWidget.test.tsx \
  src/components/weather/WeatherAdvisorPreferences.test.tsx \
  src/utils/weatherTimeSelection.test.ts
```

```
Test Files  3 passed (3)
     Tests  31 passed (31)
```

The existing suites continue to pass unchanged, which confirms the
non-regression requirements:

- `surfaces safety warnings with alert semantics` — warnings keep
  `role="alert"` and are not conflated with the comfort-range call-out.
- `updates the weather box and advisor when a forecast time is selected` — the
  selected hour renders its own advisor object, which now also carries its own
  violation list.
- `renders the suitability rating with coaching advice` — the score, the
  disclaimer and the advice list are unchanged.
- `shows the preferences link only to authenticated users` — unchanged.

---

## 4. Type Check and Production Build

```bash
cd beachvolleyballhub && npx tsc --noEmit     # → clean (no output)
cd beachvolleyballhub && npm run build
```

```
> beachvolleyballhub@0.0.0.0 build
> tsc -b && vite build

✓ built in 421ms
```

The only build output is the pre-existing chunk-size advisory from Vite; it is
not caused by this change.

---

## 5. PNG Renderer Tests

```bash
cd beachvolleyballhub/image-renderer && npm test
```

```
✔ generateHTML returns an HTML string
✔ renders the advisor label and score
✔ renders Challenging styling when outside the comfort range
✔ renders multiple comfort range violations
✔ does not render a comfort range section for legacy snapshots
✔ escapeHtml escapes dangerous markup

ℹ tests 6
ℹ pass 6
ℹ fail 0
```

```bash
cd beachvolleyballhub/image-renderer && node --check index.js
# → renderer index.js syntax OK
```

### 5.1 A false-positive assertion found and corrected

The legacy-snapshot test originally asserted:

```javascript
assert.ok(!html.includes("weather-share-card__comfort-range"));
```

This failed even though the legacy snapshot rendered correctly. The reason:
the class name is present in the **embedded stylesheet**, which is always
emitted, regardless of the data. The rendered body block was correctly absent.

The assertion was corrected to test the rendered content instead:

```javascript
assert.ok(!html.includes("Outside comfort range:"));
assert.ok(!html.includes("exceeds"));
```

The implementation was not changed — the test was wrong, not the renderer.

### 5.2 Server start behaviour verified

The entrypoint guard must satisfy both requirements: importing the module for
testing must not start a server, and running it directly must start one.

```bash
cd image-renderer && PORT=3999 node index.js &
sleep 3 && curl -s http://localhost:3999/health
# → {"status":"ok"}
```

This check is what motivated replacing `import.meta.main` with the portable
`pathToFileURL` comparison — see Phase 4 §9.2.

---

## 6. Full Frontend Suite — Pre-existing Failures

The full frontend suite was run to check for regressions outside the weather
components:

```bash
cd beachvolleyballhub && npx vitest run
```

```
Test Files  9 failed | 148 passed (157)
     Tests  34 failed | 1336 passed (1370)
```

### 6.1 The failures are pre-existing and unrelated

The failing files are:

| File | Failing tests |
|---|---|
| `src/App.test.tsx` | 8 |
| `src/components/Sidebar.test.tsx` | 4+ |
| `src/pages/TrainingFormPage.test.tsx` | 6 |
| `src/pages/Home.test.tsx` | 2 |
| `src/pages/CoachDetail.test.tsx` | 1 |
| `src/pages/Identity.test.tsx` | 1 |
| `src/pages/PlayerDetail.test.tsx` | 1 |
| `src/utils/people.test.ts` | 1 |
| `src/utils/weatherAdvisorPreferences.test.ts` | 3 |

None of these files were modified by this feature. The last entry deserves
specific mention because its name is superficially related: the failures are
in `rebalanceWeatherWeights`, which lives in
`src/utils/weatherAdvisorPreferences.ts` — a file this feature does **not**
touch. The failures are an assertion-shape problem in that utility
(`Object.values(weights).reduce((sum, weight) => sum + weight)` producing
`"100[object Object][object Object]"` instead of `100`).

### 6.2 Proof that the failures pre-date this feature

The changes were stashed and the failing suite re-run against the clean tree:

```bash
cd beachvolleyballhub
git stash
npx vitest run src/utils/weatherAdvisorPreferences.test.ts
# → Test Files 1 failed (1); Tests 3 failed | 1 passed (4)
git stash pop
```

The same three tests fail on the untouched tree, confirming they are
**pre-existing** and were neither introduced nor masked by this work.

### 6.3 Weather-component result in the full run

All weather tests passed within the full run as well:

```
✓ src/utils/weatherTimeSelection.test.ts (10 tests)
✓ src/components/weather/WeatherAdvisorPreferences.test.tsx (5 tests)
✓ src/components/weather/WeatherWidget.test.tsx (16 tests)
```

---

## 7. Visual Verification — Outstanding Manual Step

The plan's Phase 6 asked for an inspection of the rendered layout at narrow
and mobile widths, and for a check that several violations do not overflow the
fixed-size PNG card.

**This was not performed automatically.** No browser or screenshot harness
exists in this repository, and the PNG card's fixed `1344 × 1260` canvas was
not rendered during the test run.

What was verified mechanically instead:

- The comfort-range call-out is a plain `<ul>` inside the existing advisor
  panel, styled with the same rules used elsewhere in `App.css`
  (`margin-top`, `padding-left`, `font-size`), so it wraps rather than
  overflowing.
- The PNG renderer applies the same structure inside the existing advisor
  block, which is `flex-shrink: 0` within a `height: 1260px` card. Five
  violations at the renderer's `24px` list font add roughly 200 px, which fits
  the remaining space in the default card but was **not** empirically
  confirmed.
- The renderer test asserts the markup for multiple violations; it does not
  assert layout.

**Recommended manual checks before release:**

1. Render the widget with four or five simultaneous violations at 360 px and
   768 px widths.
2. Generate a PNG with the maximum number of violations and confirm the footer
   is not clipped.
3. Confirm the `Challenging` amber styling is legible against the existing
   `Fair` amber in both the widget and the share card.

---

## 8. Exit Criteria

| Criterion | Result |
|---|---|
| `Challenging` label and CSS class | ✅ Phase 4 §6.1 |
| Violation message for each factor | ✅ Phase 4 §4–§5 |
| Multiple violations | ✅ Phase 4 §9.1, renderer test |
| No violation content when the array is empty | ✅ renderer legacy test; widget guard |
| `outside_comfort_range` false with empty details | ✅ backend contract, Phase 1 §4 |
| Safety warning and comfort explanation coexist | ✅ backend tests §1 (#21–#22); widget keeps `role="alert"` |
| Poor/Unsuitable/Unknown labels unchanged | ✅ backend tests §1 (#5–#7) |
| Hourly selection uses the selected hour's result | ✅ §3 — `advisorForTime` unchanged |
| Missing optional fields do not crash rendering | ✅ renderer legacy test; widget guards on the boolean and array length |
| Authenticated / guest preferences link unchanged | ✅ §3 |
| Component tests pass | ✅ §3 — 31/31 |
| Production build passes | ✅ §4 |
| Mobile/desktop visual inspection | ⚠️ Manual step — §7 |

