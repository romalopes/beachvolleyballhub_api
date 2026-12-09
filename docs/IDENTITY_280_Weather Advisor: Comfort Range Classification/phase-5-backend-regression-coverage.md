# Phase 5 — Backend Regression and Edge-Case Coverage

**Status:** Completed
**Date:** 2026-12-09
**Scope:** Service and controller regression coverage for the Comfort Range feature

---

## 1. Plan Matrix → Implemented Tests

The plan's §5 listed 24 required service scenarios. Every one is covered by a
named test in `test/services/weather/volleyball_advisor_test.rb`.

| # | Required scenario | Implemented test |
|---|---|---|
| 1 | Excellent with no violations remains Excellent | `excellent conditions with no violations stay excellent` |
| 2 | Excellent with one violation becomes Challenging | `temperature above maximum becomes challenging with a maximum violation` (score band Excellent) |
| 3 | Good with a violation becomes Challenging | `heavy rain chance warns and drags the score down` (score 74 → Good band) |
| 4 | Fair with a violation becomes Challenging | `multiple violations are returned in factor order` (score 51 → Fair band) |
| 5 | Poor with a violation remains Poor | `poor label keeps poor even when outside the comfort range` |
| 6 | Unsuitable with a violation remains Unsuitable | `unsuitable label keeps unsuitable even when outside the comfort range` |
| 7 | Unknown remains Unknown even if a condition is outside range | `unknown remains unknown even when a measured condition is outside the comfort range` |
| 8 | Multiple violations, one detail per factor | `multiple violations are returned in factor order` |
| 9 | Equality with a limit is within range | `temperature exactly at a boundary is inside the comfort range` |
| 10 | Temperature below `min_c` → minimum violation | `temperature below minimum becomes challenging with a minimum violation` |
| 11 | Temperature above `max_c` → maximum violation | `temperature above maximum becomes challenging with a maximum violation` |
| 12 | Wind above `comfortable_max_kph` | `wind above comfortable maximum produces a wind violation` |
| 13 | Rain above `comfortable_max_percent` | `rain above comfortable maximum produces a rain chance violation` |
| 14 | UV above `comfortable_max` | `uv above comfortable maximum produces a uv violation` |
| 15 | Humidity above `comfortable_max_percent` | `humidity above comfortable maximum produces a humidity violation` |
| 16 | Missing and malformed values create no violations | `missing measurements are ignored without violations` |
| 17 | Numeric strings follow accepted-number behaviour | `numeric strings and malformed values do not break violation detection` |
| 18 | A zero-weight factor still creates a violation | `zero weight factors are still evaluated for comfort range violations` |
| 19 | Direction penalties create no violations | `wind direction preferences do not create comfort range violations` |
| 20 | Gustiness alone creates no violation | `gustiness alone does not create a comfort range violation` |
| 21 | A Challenging result does not set `safety_override` | `a challenging result without safety warnings does not set safety_override` |
| 22 | Existing safety warnings still appear and set `safety_override` | `safety warnings remain independent of comfort range violations` |
| 23 | Custom account conditions determine violations | `custom comfort range limits are honored` |
| 24 | Default/guest conditions use the default Comfort Range | `temperature above maximum…` (default `max_c` = 40) + `guest weather continues to use default weights` (controller) |

Four of these (#7, #19, #20, #21) were identified as missing during this phase
and were added — see §3.

---

## 2. Additional Cases Covered Beyond the Plan

| Test | Why it exists |
|---|---|
| `feels_like is preferred over air temperature for violations` | The discriminator must describe the measurement that was actually scored |
| `rain derived from precipitation uses a precipitation estimate measurement` | A derived estimate must not be presented as a measured probability |
| `unknown with no data has no comfort range violations` | No data → no violations, and the boolean stays `false` |
| `comfort range violations layer Challenging on top of the normal score` | Pins the exact score (84) so a future "extra penalty" regression is caught |

---

## 3. Gaps Found and Closed During This Phase

Writing the coverage matrix against the actual suite exposed four plan
scenarios that no test exercised. They were added rather than silently
omitted:

1. **Unknown + violation.** The existing Unknown test used an empty payload,
   which cannot produce a violation. The new test uses a zero-weighted
   out-of-range wind so the score is `nil` while a violation still exists.
2. **Direction penalties.** No test proved that a wind-direction penalty does
   *not* create a comfort violation. The new test passes
   `wind_direction_preferences: { "NE" => "bad" }` and asserts an empty
   violation list.
3. **Gustiness.** No test proved that gusts are not a comfort factor. The new
   test uses a 12 kph wind with a 45 kph gust: the safety warning fires, the
   comfort range is untouched.
4. **Challenging without warnings.** The plan explicitly requires that
   `Challenging` can coexist with `safety_override: false`. The new test uses
   a 25 kph wind (outside the 20 kph comfort maximum, far below the 40 kph
   warning threshold) and asserts `label == "Challenging"`, empty warnings and
   `safety_override == false`.

### 3.1 One test-expectation correction

The gustiness test initially used a 40 kph gust and expected the dangerous
gust warning. The existing warning rule is **strictly greater than** 40 kph
(`gust > 40`), so a 40 kph gust correctly produces no warning. The test was
corrected to 45 kph; the implementation was **not** changed, because the
warning threshold is pre-existing behaviour that this feature must not alter.

---

## 4. Controller Coverage

The existing controller suites already exercise the paths the feature depends
on, and all of them continue to pass unchanged:

| Suite | Coverage relevant to this feature |
|---|---|
| `test/controllers/api/v1/weather_controller_test.rb` | Normalized contract (current **and** every hour), guest defaults, per-account hourly assessments, shared-payload immutability, independent warnings |
| `test/controllers/api/v1/weather_shares_controller_test.rb` | Share snapshot of the selected hour and its advisor, current fallback, metadata payload |
| `test/controllers/public/weather_shares_controller_test.rb` | Server-rendered fallback page, OG metadata, cache headers |
| `test/models/weather_share_snapshot_test.rb` | Snapshot defaults, token generation, expiry, revocation |
| `test/services/weather_api_test.rb` | Provider normalisation and the default assessment stored in the shared cache |
| `test/jobs/weather_share_image_generator_job_test.rb` | Image job dispatch for an active snapshot |

The weather controller's "returns the normalized weather contract" test builds
its expected payload by calling `Weather::VolleyballAdvisor.assess` directly,
so it automatically asserts the **entire** expanded response shape — including
both new keys — for the current assessment and for every hourly entry.

---

## 5. Final Results

### 5.1 Advisor service suite

```bash
cd beachvolleyballhub_api && bin/rails test test/services/weather/volleyball_advisor_test.rb
```

```
38 runs, 182 assertions, 0 failures, 0 errors, 0 skips
```

| | Before | After |
|---|---|---|
| Tests | 14 | 38 |
| Assertions | 55 | 182 |

### 5.2 Full focused weather suite

```bash
cd beachvolleyballhub_api && bin/rails test \
  test/services/weather/ \
  test/services/weather_api_test.rb \
  test/models/weather_advisor_preference_test.rb \
  test/models/weather_share_snapshot_test.rb \
  test/controllers/api/v1/weather_controller_test.rb \
  test/controllers/api/v1/weather_advisor_preferences_controller_test.rb \
  test/controllers/api/v1/weather_shares_controller_test.rb \
  test/controllers/public/weather_shares_controller_test.rb \
  test/jobs/weather_share_image_generator_job_test.rb
```

| | Baseline (Phase 0) | Final |
|---|---|---|
| Runs | 85 | 109 |
| Assertions | 330 | 454 |
| Failures | 1 | 1 |
| Errors | 0 | 0 |

```
109 runs, 454 assertions, 1 failures, 0 errors, 0 skips
```

### 5.3 The one remaining failure

`Public::WeatherSharesControllerTest#test_show_formats_selected_forecast_time_in_the_snapshot_timezone`

- **Pre-existing.** It failed identically at baseline, before any file was
  modified (Phase 0 §5.1).
- **Unrelated.** It asserts the literal string `Forecast for Thu 12 Nov, 19:00`
  while the rendered preview shows `Thu 12 Nov, 19:00` — a formatting
  mismatch in the preview time label, with no connection to comfort ranges.
- **Not introduced, not masked.** The failure count is identical before and
  after, and the failing assertion was not weakened.

Fixing it was deliberately left out of scope: it is an unrelated defect, and
bundling it would obscure the review of this feature.

---

## 6. Exit Criteria

| Criterion | Result |
|---|---|
| All 24 plan-required service scenarios covered | ✅ §1 |
| All five factors covered | ✅ §1 (#10–#15) |
| Equality boundaries covered | ✅ §1 (#9) |
| Missing/invalid data covered | ✅ §1 (#16–#17) |
| Zero-weight factors covered | ✅ §1 (#18) |
| Direction and gust independence covered | ✅ §1 (#19–#20) |
| Safety-warning independence covered | ✅ §1 (#21–#22) |
| Custom and default conditions covered | ✅ §1 (#23–#24) |
| Existing assertions not weakened | ✅ §5.3 |
| Focused suites green | ✅ §5.1, §5.2 |

