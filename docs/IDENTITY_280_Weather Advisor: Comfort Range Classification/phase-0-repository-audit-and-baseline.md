# Phase 0 — Repository Re-audit and Baseline

**Status:** Completed
**Date:** 2026-12-09
**Scope:** BeachVolleyballHub Rails API + React/Vite frontend + PNG image renderer

---

## 1. Repository State at Audit Time

| Repository | Branch | HEAD | Notes |
|---|---|---|---|
| `beachvolleyballhub_api` | `main` | `6dfd365` | Plan was written against `5ed8c5d` |
| `beachvolleyballhub` (frontend) | `main` | `9686af3` | Includes `image-renderer/` |

Both working trees were clean at the start of the audit (an unrelated
untracked `docs/IDENTITY_283_Testing Audit and Implementation/` directory was
present in the API tree at the very beginning of the session and was never
touched by this work).

### 1.1 Plan-drift check

```bash
git diff 5ed8c5d749f049312ee19e52adeacc84df7e9f62..HEAD -- \
  app/services/weather app/controllers/api/v1/weather_controller.rb \
  app/controllers/api/v1/weather_shares_controller.rb \
  app/models/weather_advisor_preference.rb app/models/weather_share_snapshot.rb \
  test/services/weather test/controllers/api/v1/weather_controller_test.rb \
  test/controllers/api/v1/weather_shares_controller_test.rb
```

**Result: empty.** None of the weather files changed between the commit the
plan inspected and the commit the implementation started from, so the plan's
repository audit was still accurate for the code paths it describes.

### 1.2 Remote-name discrepancy

The plan and issue refer to `romalopes/beachvolleyballhub_api` and
`romalopes/beachvolleyballhub_frontend`; the local remotes are
`romalopes/beachvolleyballproject_api` and `romalopes/beachvolleyballproject`.
This is an administrative naming difference only — the local API tree contains
the exact audited commit — but the target remote must be confirmed before
branch/PR work.

---

## 2. Call-Site Map

`Weather::VolleyballAdvisor.assess` has exactly **four** production call
sites:

| # | File | Line | Purpose |
|---|---|---|---|
| 1 | `app/controllers/api/v1/weather_controller.rb` | 44 | Per-forecast-hour assessment |
| 2 | `app/controllers/api/v1/weather_controller.rb` | 57 | Current-conditions assessment |
| 3 | `app/services/weather_api.rb` | 86 | Default assessment written into the shared provider cache |
| 4 | `app/controllers/api/v1/weather_shares_controller.rb` | 165 | Weather-share snapshot assessment |

Call sites 1, 2 and 4 are the personalization boundary. Call site 3 must
**never** receive account-specific preferences.

### 2.1 Response shape before this feature

```ruby
{
  score: rating,
  label: label_for(rating),
  advice: advice,
  warnings: warnings,
  safety_override: warnings.any?
}
```

Every endpoint returned exactly these five keys.

---

## 3. Verified Preference Contract

`Weather::AdvisorPreferences::CONDITIONS` (unchanged by this feature):

```ruby
temperature: { min_c: 5.0, ideal_min_c: 17.0, ideal_max_c: 28.0, max_c: 40.0 }
wind:        { ideal_max_kph: 10.0, comfortable_max_kph: 20.0, high_kph: 40.0 }
rain:        { preferred_max_percent: 20.0, comfortable_max_percent: 40.0, high_percent: 80.0 }
uv:          { preferred_max: 3.0, comfortable_max: 6.0, high: 10.0 }
humidity:    { preferred_max_percent: 60.0, comfortable_max_percent: 70.0, high_percent: 90.0 }
```

The preferences UI in
`src/components/weather/WeatherAdvisorPreferences.tsx` labels these fields
unambiguously:

- `min_c` → **Minimum comfortable**
- `ideal_min_c` / `ideal_max_c` → **Ideal minimum** / **Ideal maximum**
- `max_c` → **Maximum comfortable**
- `comfortable_max_*` → **Comfortable maximum**

This settles discrepancy **D1** below: `max_c`, not `ideal_max_c`, is the
temperature comfort maximum.

---

## 4. Discrepancies Found Between the Plan and the Code

The plan asked the coding agent to flag inconsistencies. Seven were found.

### D1 — Temperature examples contradicted the binding rule (plan-internal)

The plan's normative table (§3.3) maps temperature to `min_c` / `max_c`, but
its JSON and wording examples use a **28 °C maximum**, which is
`ideal_max_c`. The preferences UI settles the ambiguity: `max_c` is the
comfort maximum.

**Resolution:** implement `min_c` / `max_c`. The 28 °C examples are treated as
*custom-preference* examples and are annotated as such in the updated plan.

### D2 — Share scope was under-specified

Aligning the share assessment inputs is necessary but not sufficient:

- `WeatherShareSnapshot` persists a subset of the advisor result and drops any
  new fields.
- `volleyball_assessment` reconstructs that reduced subset.
- The PNG generator consumes the same reduced result.
- `WeatherShareCard` declared a **second, duplicated** inline volleyball type
  instead of reusing `WeatherVolleyball`.
- `Challenging` had no styling in the React share card, the Rails fallback
  page, or the PNG renderer.

**Resolution:** full share consistency was adopted (see Phase 1).

### D3 — The PNG renderer had no runnable test suite

`image-renderer/package.json` defined `"test": "node --test test.js"` but
`test.js` did not exist, and the main frontend build does not exercise this
separate Node package.

**Resolution:** `image-renderer/test.js` was added and `generateHTML` was
exported so it can be unit-tested without launching a server (Phase 4).

### D4 — Preferences UI copy would become stale

`WeatherAdvisorPreferences.tsx` stated that the only labels are Excellent,
Good, Fair, Poor and Unsuitable. After this feature the copy must explain the
`Challenging` final label.

**Resolution:** copy updated in Phase 4.

### D5 — An existing assertion legitimately had to change

The advisor service test asserted that 85 % rain produced `Good`. Under the
new product rules that result is outside the comfort range and the score band
is `Good`, so the final label becomes `Challenging`.

**Resolution:** the assertion was updated with an explanatory comment, and the
violation payload was asserted alongside it (Phase 2).

### D6 — The service test helper could not express the new cases

`volleyball_advisor_test.rb`'s helper only accepted `current`,
`rain_chance_percent` and `weights`, so custom conditions and direction
preferences could not be tested.

**Resolution:** the helper was extended (Phase 2).

### D7 — Boundary semantics interact with existing scoring quirks

Temperature exactly equal to `max_c` (40 °C) is **inside** the comfort range
(no violation) but the pre-existing scoring ladder uses `temperature < max_c`
for its decay branch, so 40 °C scores 20/100 and the overall label is `Good`,
not `Excellent`. This is existing scoring behaviour and was deliberately **not**
changed — the two concerns are independent.

**Resolution:** documented in the test suite so the distinction is explicit
(Phase 2).


---

## 5. Baseline Test Results

### 5.1 Backend

```bash
cd beachvolleyballhub_api && bin/rails test \
  test/services/weather/volleyball_advisor_test.rb \
  test/services/weather_api_test.rb \
  test/models/weather_advisor_preference_test.rb \
  test/models/weather_share_snapshot_test.rb \
  test/controllers/api/v1/weather_controller_test.rb \
  test/controllers/api/v1/weather_advisor_preferences_controller_test.rb \
  test/controllers/api/v1/weather_shares_controller_test.rb \
  test/controllers/public/weather_shares_controller_test.rb \
  test/jobs/weather_share_image_generator_job_test.rb
```

```
85 runs, 330 assertions, 1 failures, 0 errors, 0 skips
```

The single failure is **pre-existing and unrelated** to this feature:
`Public::WeatherSharesControllerTest#test_show_formats_selected_forecast_time_in_the_snapshot_timezone`
expects the literal string `Forecast for Thu 12 Nov, 19:00` while the rendered
preview shows `Thu 12 Nov, 19:00`. The failure was present before any change
was made and is unchanged by this work.

### 5.2 Frontend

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

### 5.3 PNG image renderer

```bash
cd beachvolleyballhub/image-renderer
ls test.js            # → No such file or directory  (pre-existing)
node --check index.js # → renderer index.js syntax OK
```

The renderer package had **no runnable test command** at baseline.

---

## 6. Exit Criteria

| Criterion | Result |
|---|---|
| Verified file map | ✅ §2–§3 |
| Call-site map | ✅ §2 (4 production call sites) |
| Response shape at each endpoint | ✅ §2.1 |
| Share scope decision | ✅ Phase 1 |
| Recorded test baseline | ✅ §5 |
| Discrepancies reported | ✅ §4 (D1–D7) |

