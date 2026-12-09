# Phase 2 — Backend Comfort Range Evaluation

**Status:** Completed
**Date:** 2026-12-09
**Scope:** `app/services/weather/volleyball_advisor.rb` + service tests

---

## 1. Files Changed

| File | Change |
|---|---|
| `app/services/weather/volleyball_advisor.rb` | Comfort range evaluation, `Challenging` override, shared measurement readers |
| `test/services/weather/volleyball_advisor_test.rb` | 20 new tests, 1 justified assertion update, extended helper |

No other backend file needed to change for the evaluation logic itself.

---

## 2. Implementation

### 2.1 Comfort range configuration

```ruby
COMFORT_RANGE_FACTORS = {
  temperature: { min_key: "min_c", max_key: "max_c", unit: "\u00B0C" },
  wind:        { max_key: "comfortable_max_kph", unit: "km/h" },
  rain:        { max_key: "comfortable_max_percent", unit: "%" },
  uv:          { max_key: "comfortable_max", unit: "index" },
  humidity:    { max_key: "comfortable_max_percent", unit: "%" }
}.freeze

COMFORT_RANGE_FACTOR_ORDER = %i[temperature wind rain uv humidity].freeze
```

The limit keys are the **existing** preference keys — no new thresholds were
introduced and no default was hard-coded in the advisor.
`COMFORT_RANGE_FACTOR_ORDER` guarantees a stable presentation order
independent of hash iteration order.

### 2.2 `assess` — final-label precedence

```ruby
def assess
  rating = score
  original_label = label_for(rating)
  violations = comfort_range_violations
  outside = violations.any?
  label = if outside && %w[Excellent Good Fair].include?(original_label)
            "Challenging"
          else
            original_label
          end
  {
    score: rating,
    label: label,
    advice:,
    warnings:,
    safety_override: warnings.any?,
    outside_comfort_range: outside,
    comfort_range_violations: violations
  }
end
```

Key properties:

- `rating` is computed by the **unchanged** `score` method.
- `warnings` and `advice` are the **unchanged** methods, so safety behaviour is
  untouched.
- `Challenging` replaces a label only when the original band is Excellent,
  Good or Fair. A worse band is never downgraded.
- The score is never modified by the violation logic.

### 2.3 Violation detection

```ruby
def comfort_range_violations
  violations = []
  COMFORT_RANGE_FACTORS.each do |factor, spec|
    reading = send(:"#{factor}_reading")
    next unless reading

    value = reading.fetch(:value)
    limits = @conditions.fetch(factor)

    if spec.key?(:min_key) && value < limits.fetch(spec.fetch(:min_key))
      violations << build_violation(factor, value, spec, limits.fetch(spec.fetch(:min_key)), "minimum", reading.fetch(:measurement))
    elsif spec.key?(:max_key) && value > limits.fetch(spec.fetch(:max_key))
      violations << build_violation(factor, value, spec, limits.fetch(spec.fetch(:max_key)), "maximum", reading.fetch(:measurement))
    end
  end

  violations.sort_by { |violation| COMFORT_RANGE_FACTOR_ORDER.index(violation[:factor].to_sym) }
end
```

Notes:

- Strict `<` / `>` comparisons give the required **inclusive** boundary
  semantics — a value exactly equal to a limit is inside the range.
- `@conditions` is the already-normalized condition set, so defaults and
  account overrides are handled identically.
- `build_violation` uses `.compact` so factors without a discriminator omit
  the `measurement` key instead of emitting `null`.

### 2.4 Shared measurement readers

To prevent the scoring path and the range path from drifting apart, five
reader methods were introduced and the two affected scoring methods were
rewritten to consume them:

| Reader | Resolution |
|---|---|
| `temperature_reading` | `feels_like_c` first, then `temperature_c`; returns `measurement: "feels_like"` / `"air_temperature"` |
| `rain_reading` | `@rain_chance` (already numeric) first, otherwise the existing `precipitation_mm` buckets; returns `measurement: "rain_chance"` / `"precipitation_estimate"` |
| `wind_reading` | `wind_kph` |
| `uv_reading` | `uv_index` |
| `humidity_reading` | `humidity_percent` |

`temperature_score` and `rain_score` now read their value from
`temperature_reading` / `rain_reading`. The **scoring thresholds and formulas
are unchanged** — only the value resolution was factored out, so a violation
can never be reported against a different measurement than the one that was
scored.

### 2.5 `outside_comfort_range?`

A public predicate was added for callers that need the boolean without
inspecting the array:

```ruby
def outside_comfort_range?
  comfort_range_violations.any?
end
```

---

## 3. Test Coverage Added

The service test helper was extended to accept `conditions`,
`wind_direction_preferences` and `beach_wind_direction_preferences`, closing
discrepancy **D6**.

| Test | Purpose |
|---|---|
| `excellent conditions with no violations stay excellent` | Baseline: no violation → no change |
| `temperature above maximum becomes challenging with a maximum violation` | Temperature max + full detail payload |
| `temperature below minimum becomes challenging with a minimum violation` | Temperature min |
| `feels_like is preferred over air temperature for violations` | `measurement: "feels_like"` |
| `temperature exactly at a boundary is inside the comfort range` | Boundary semantics (discrepancy D7) |
| `wind above comfortable maximum produces a wind violation` | Wind factor |
| `rain above comfortable maximum produces a rain chance violation` | Rain factor, direct chance |
| `rain derived from precipitation uses a precipitation estimate measurement` | Precipitation fallback + discriminator |
| `uv above comfortable maximum produces a uv violation` | UV factor |
| `humidity above comfortable maximum produces a humidity violation` | Humidity factor |
| `multiple violations are returned in factor order` | Deterministic ordering, all five factors |
| `poor label keeps poor even when outside the comfort range` | Label precedence |
| `unsuitable label keeps unsuitable even when outside the comfort range` | Label precedence |
| `unknown with no data has no comfort range violations` | Unknown band |
| `missing measurements are ignored without violations` | Missing data |
| `numeric strings and malformed values do not break violation detection` | Numeric strings, malformed and infinite values |
| `zero weight factors are still evaluated for comfort range violations` | Zero-weight independence |
| `comfort range violations layer Challenging on top of the normal score` | Score is normal scoring, no extra penalty |
| `safety warnings remain independent of comfort range violations` | Warnings / `safety_override` independence |
| `custom comfort range limits are honored` | Account-specific conditions |

### 3.1 Justified assertion update (discrepancy D5)

```ruby
# before
assert_equal 74, result[:score] # 25% rain weight drops a perfect day to "Good"
assert_equal "Good", result[:label]

# after
assert_equal 74, result[:score] # 25% rain weight drops a perfect day to "Good" band
assert_equal "Challenging", result[:label] # rain is outside the comfort range
assert result[:outside_comfort_range]
```

The numerical score is unchanged (74); only the final label changes, exactly as
the product rules require.

---

## 4. Result

```bash
cd beachvolleyballhub_api && bin/rails test test/services/weather/volleyball_advisor_test.rb
```

```
34 runs, 166 assertions, 0 failures, 0 errors, 0 skips
```

(The suite grew from 14 tests / 55 assertions to 34 tests / 166 assertions.)

