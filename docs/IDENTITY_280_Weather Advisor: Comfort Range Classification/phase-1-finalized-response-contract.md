# Phase 1 — Finalized Response Contract

**Status:** Completed
**Date:** 2026-12-09
**Scope:** Backend response shape, factor/limit identifiers, units, share scope

---

## 1. Decision Summary

| Question | Decision |
|---|---|
| Temperature comfort boundaries | `min_c` / `max_c` (**not** `ideal_max_c`) |
| New displayed label | `Challenging` — the only one |
| Label precedence | Excellent / Good / Fair → `Challenging`; Poor / Unsuitable / Unknown unchanged |
| Numeric score | Unchanged; `Challenging` is layered on top of the normal score |
| `score_label` exposed? | **No** — no consumer requires it |
| Boolean field | `outside_comfort_range` |
| Detail array | `comfort_range_violations` |
| Violation ordering | Deterministic: temperature, wind, rain, UV, humidity |
| Share scope | **Full consistency** — snapshot persistence, metadata, React card, Rails fallback, PNG renderer |

---

## 2. Response Contract

All existing fields are preserved and unchanged:

```json
{
  "score": 84,
  "label": "Challenging",
  "advice": [],
  "warnings": [],
  "safety_override": false,
  "outside_comfort_range": true,
  "comfort_range_violations": [
    {
      "factor": "temperature",
      "value": 41.0,
      "unit": "°C",
      "limit_type": "maximum",
      "limit": 40.0,
      "measurement": "feels_like"
    }
  ]
}
```

### 2.1 Violation object

| Field | Type | Notes |
|---|---|---|
| `factor` | `"temperature" \| "wind" \| "rain" \| "uv" \| "humidity"` | Stable identifier |
| `value` | number | The measured value used for the comparison |
| `unit` | `"°C" \| "km/h" \| "%" \| "index"` | `"index"` is used for UV (dimensionless) |
| `limit_type` | `"minimum" \| "maximum"` | Stable identifier |
| `limit` | number | The configured comfort boundary that was breached |
| `measurement` | optional string | Discriminator for how the value was resolved |

`measurement` values and their meanings:

| Value | Applies to | Meaning |
|---|---|---|
| `feels_like` | temperature | `feels_like_c` was used |
| `air_temperature` | temperature | `temperature_c` was used (feels-like absent/invalid) |
| `rain_chance` | rain | `rain_chance_percent` was used |
| `precipitation_estimate` | rain | Derived from `precipitation_mm` by the existing buckets |

The discriminator exists for one concrete reason: the frontend must not
describe a precipitation-derived estimate as a directly measured rain
probability, and it must not describe air temperature as feels-like.

Factors without a meaningful discriminator (wind, UV, humidity) omit the key
entirely rather than sending `null`.

---

## 3. Temperature Resolution (Discrepancy D1)

The plan's normative rule and its worked examples disagreed.

| Source | Implies temperature maximum |
|---|---|
| Plan §3.3 normative table | `max_c` (default **40 °C**) |
| Plan §3.5 / §4 JSON and wording examples | 28 °C (= `ideal_max_c`) |
| Preferences UI label | `max_c` → "Maximum comfortable" |

**Decision:** `min_c` / `max_c` is authoritative, because it is the only
reading consistent with the normative table *and* the user-facing label. The
28 °C figures are retained in the updated plan but explicitly annotated as
**custom-preference** examples so they can no longer be read as defaults.

The same decision fixes the wording examples used by the frontend and the PNG
renderer: the UI always renders the limit it received from the API, so it is
correct for any configured maximum.

---

## 4. Boundary and Evaluation Semantics

| Rule | Behaviour |
|---|---|
| Equality with a limit | **Within** range (no violation) |
| Temperature below `min_c` | `limit_type: "minimum"` |
| Temperature above `max_c` | `limit_type: "maximum"` |
| Wind above `comfortable_max_kph` | `limit_type: "maximum"` |
| Rain above `comfortable_max_percent` | `limit_type: "maximum"` |
| UV above `comfortable_max` | `limit_type: "maximum"` |
| Humidity above `comfortable_max_percent` | `limit_type: "maximum"` |
| Missing / non-numeric / non-finite | No violation |
| Zero scoring weight | **Still** evaluated — weight governs score contribution, not comfort |
| Gustiness | Not a comfort factor; no gust setting exists |
| Wind-direction preferences | Never create violations; they only affect the wind score |
| `outside_comfort_range` | True whenever **any** violation exists, regardless of the final label |

`outside_comfort_range` is deliberately independent of the final label. A
`Poor` or `Unsuitable` result that is outside the comfort range reports
`outside_comfort_range: true` with the violation list, while keeping its
worse score label. `Unknown` (no usable score) behaves the same way.

### 4.1 Lower bounds

Only temperature has a lower comfort bound. Wind, rain, UV and humidity have
upper comfort limits only, and no minimum was invented for them.

---

## 5. Share Scope Decision (Discrepancy D2)

The plan left this open: *"the coding agent must decide whether the scope of
this task includes share snapshots."*

**Decision: include full share consistency.**

Rationale:

1. A weather share is a snapshot of the **same** advisor assessment. If the
   share path keeps using default conditions while the main endpoint uses the
   account's effective conditions, a shared card can contradict the user's own
   screen — the exact inconsistency the plan asked to avoid.
2. The share card renders a suitability label. Shipping `Challenging` without
   an explanation, or without styling, would be a visibly broken result.
3. All three share presentations (React card, Rails fallback, PNG renderer)
   live in the two repositories under change, so no external dependency was
   needed to complete the scope.

Consequences:

- The share assessment now receives the account's weights, effective
  conditions and general wind-direction preferences.
- The snapshot persists the two new fields and exposes them through
  `volleyball_assessment`, so share metadata and the image-generator payload
  carry them automatically.
- Existing snapshot rows keep working: the new columns are `NOT NULL` with
  defaults (`false` / `[]`), so historical shares report no violations and no
  backfill is required. Historical shares are deliberately **not** recomputed,
  because the account's current preferences would not reflect the preferences
  in force when the snapshot was taken.

---

## 6. Exit Criteria

| Criterion | Result |
|---|---|
| Violation object and identifiers defined | ✅ §2.1 |
| Units and measurement fallbacks confirmed | ✅ §2.1, §4 |
| Boolean false / empty array when no violations | ✅ §2, §4 |
| `score_label` decision | ✅ §1 — omitted |
| Existing fields preserved | ✅ §2 |
| Share contract decided | ✅ §5 |

