# Phase 4 — Frontend Types and Rendering

**Status:** Completed
**Date:** 2026-12-09
**Scope:** React/Vite frontend, Rails fallback share page, PNG image renderer

---

## 1. Files Changed

| Repository | File | Change |
|---|---|---|
| frontend | `src/api.ts` | `WeatherVolleyball` extended; `WeatherComfortRangeViolation` added |
| frontend | `src/utils/weatherComfortRange.ts` | **New** — shared presentation helpers |
| frontend | `src/components/weather/WeatherWidget.tsx` | Renders comfort-range violations |
| frontend | `src/components/weather/WeatherShareCard.tsx` | Uses shared API types; renders violations; severity-class prefix fixed |
| frontend | `src/components/weather/WeatherAdvisorPreferences.tsx` | Copy explains the `Challenging` label (discrepancy D4) |
| frontend | `src/App.css` | `Challenging` + comfort-range styles |
| frontend | `image-renderer/index.js` | `Challenging` styles, violation HTML, exported `generateHTML`, entrypoint guard |
| frontend | `image-renderer/test.js` | **New** — renderer test suite (discrepancy D3) |
| api | `app/views/public/weather_shares/show.html.erb` | Rails fallback: `Challenging` styles + violations |

---

## 2. API Types (`src/api.ts`)

```typescript
export interface WeatherVolleyball {
  score: number | null;
  label: string;
  advice: string[];
  warnings: string[];
  safety_override: boolean;
  outside_comfort_range: boolean;
  comfort_range_violations: WeatherComfortRangeViolation[];
}

/** A single measured factor that falls outside its configured comfort range. */
export interface WeatherComfortRangeViolation {
  factor: "temperature" | "wind" | "rain" | "uv" | "humidity";
  value: number;
  unit: "°C" | "km/h" | "%" | "index";
  limit_type: "minimum" | "maximum";
  limit: number;
  /** How the measured value was resolved (optional for factors without a discriminator). */
  measurement?: "feels_like" | "air_temperature" | "rain_chance" | "precipitation_estimate";
}
```

Literal unions mirror the backend contract exactly, so an unexpected factor or
unit is a compile-time error rather than a runtime surprise.

---

## 3. Shared Presentation Utility (`src/utils/weatherComfortRange.ts`)

`WeatherWidget` and `WeatherShareCard` both need to turn a violation into
human-readable text. The logic lives in one new module:

```typescript
export function comfortFactorName(factor: string): string
export function comfortMeasurementLabel(measurement?: string): string
export function formatViolationValue(v: WeatherComfortRangeViolation): string
export function formatViolationLimit(v: WeatherComfortRangeViolation): string
```

The module holds **presentation only**. The frontend never recalculates
whether a condition is out of range — it only formats what the API decided.

---

## 4. `WeatherWidget.tsx`

The advisor block renders a comfort-range call-out **after** the safety
warnings and coaching advice, keeping the two concerns visually separate:

```tsx
{volleyball.outside_comfort_range && volleyball.comfort_range_violations.length > 0 && (
  <div className="weather-advisor-comfort-range">
    <p className="weather-advisor-comfort-range-title">
      Outside comfort range:
    </p>
    <ul className="weather-advisor-comfort-range-list">
      {volleyball.comfort_range_violations.map((violation) => (
        <li key={`${violation.factor}-${violation.value}`}>
          {comfortFactorName(violation.factor)} {formatViolationValue(
            violation,
          )} exceeds {violation.limit_type} of {formatViolationLimit(violation)}
        </li>
      ))}
    </ul>
  </div>
)}
```

Preserved behaviour:

- The score and the final label are rendered exactly as before.
- Safety warnings keep their own `role="alert"` elements.
- The playing-suitability disclaimer is unchanged.
- The authenticated "Configure Weather Preferences" link is unchanged.
- The selected forecast hour already flows through
  `advisorForTime(weather, selectedHour)`, which returns the **whole** hourly
  advisor object. Because the violation list is part of that object, the
  selected hour automatically shows its own violations — no change to
  `weatherTimeSelection.ts` was required.

---

## 5. `WeatherShareCard.tsx`

### 5.1 Duplicated type removed

The component declared its own inline volleyball type. It now imports the
shared contract:

```typescript
import type { WeatherVolleyball } from "../../api";
...
volleyball: WeatherVolleyball;
```

This means the share card and the main widget cannot drift apart, and the
share card is automatically covered by any future change to the API contract.

### 5.2 Severity-class prefix corrected

The card's `severityClass` helper produced `weather-advisor--<label>` while the
card's own blocks are named `weather-share-card__*`. It now produces
`weather-share-card__advisor--<label>`, matching the BEM naming used by the
card's CSS.

### 5.3 Violation rendering

The same call-out block as the widget is rendered inside the advisor panel,
using the same shared utility helpers.

---

## 6. Styling (`src/App.css`)

### 6.1 `Challenging`

`Challenging` is a **caution** state, not a safety state, so it uses the same
amber family as `Fair` and keeps the safety colours (`red`) reserved for
`Unsuitable`:

```css
.weather-advisor-label--challenging { color: var(--amber-500); }
.weather-advisor-label--challenging::before {
  background: var(--amber-500);
  box-shadow: 0 0 8px var(--amber-500);
}
.weather-advisor--challenging { border-left-color: var(--amber-600); }
```

Equivalent rules were added for the share card
(`.weather-share-card__advisor-label--challenging`,
`.weather-share-card__advisor--challenging`).

### 6.2 Comfort-range call-out

```css
.weather-advisor-comfort-range,
.weather-share-card__comfort-range { margin-top: 0.6rem; }
.weather-advisor-comfort-range-title,
.weather-share-card__comfort-range-title {
  margin: 0 0 0.35rem;
  font-size: 0.75rem;
  font-weight: 700;
  color: var(--amber-600);
  text-transform: uppercase;
  letter-spacing: 0.05em;
}
.weather-advisor-comfort-range-list,
.weather-share-card__comfort-range-list {
  margin: 0;
  padding-left: 1.1rem;
  color: var(--text-secondary);
  font-size: 0.85rem;
}
```

One set of rules serves both components, consistent with the existing
convention in this stylesheet where related selectors are grouped.

---

## 7. Preferences Copy (`WeatherAdvisorPreferences.tsx`)

The label list previously read:

> Labels are Excellent (85+), Good (70+), Fair (50+), Poor (30+), and
> Unsuitable (below 30).

It now continues:

> … and Unsuitable (below 30). When a result in the Excellent, Good, or Fair
> band is outside your configured comfort range for temperature, wind, rain,
> UV, or humidity, it is shown as Challenging instead.

This closes discrepancy **D4** and explains the new label where users
configure the thresholds that drive it.

---

## 8. Rails Fallback Share Page

`app/views/public/weather_shares/show.html.erb` renders a server-side preview
for crawlers and non-JS visitors. It gained:

- `.preview-label--challenging` and `.preview-time-value--challenging` colours,
- `.preview-comfort-range*` styles,
- an ERB block that lists the snapshot's persisted violations.

The block reads the persisted columns, so it renders historical snapshots
correctly (they have no violations):

```erb
<% if @snapshot.volleyball_outside_comfort_range && @snapshot.volleyball_comfort_range_violations.any? %>
  <div class="preview-comfort-range">
    <p class="preview-comfort-range-title">Outside comfort range:</p>
    <ul class="preview-comfort-range-list">
      <% @snapshot.volleyball_comfort_range_violations.each do |violation| %>
        <li>
          <%= violation["factor"].to_s.humanize %> <%= violation["value"] %><%= violation["unit"] %>
          exceeds <%= violation["limit_type"] %> of <%= violation["limit"] %><%= violation["unit"] %>
        </li>
      <% end %>
    </ul>
  </div>
<% end %>
```

---

## 9. PNG Image Renderer (`image-renderer/index.js`)

### 9.1 Rendering

- `Challenging` colours for the time badge, the advisor border and the advisor
  label.
- `.weather-share-card__comfort-range*` styles.
- A violation list rendered after the advice list, built with the same wording
  as the React card and with a local `comfortLabel()` helper for factor names.

The renderer receives the violations through the existing snapshot payload, so
no change was needed in the Rails `WeatherShareImageGenerator`.

### 9.2 Testability (discrepancy D3)

`generateHTML` and `escapeHtml` are now exported, and the HTTP server only
starts when the file is the process entrypoint:

```javascript
// Only start the HTTP server when this file is the process entrypoint.
// `import.meta.main` is not used because it requires Node >= 20.11 while this
// package declares `engines.node >= 20.0.0`.
const isEntrypoint =
  process.argv[1] && import.meta.url === pathToFileURL(process.argv[1]).href;

if (isEntrypoint) {
  const PORT = process.env.PORT || 3002;
  app.listen(PORT, "0.0.0.0", () => {
    console.log(`Image renderer listening on port ${PORT}`);
  });
}
```

**Why not `import.meta.main`:** it was the first implementation, but it is only
available from Node 20.11. The package declares `engines.node >= 20.0.0` and
the Dockerfile uses `node:20-slim`, so on Node 20.0–20.10 the server would
have started **never** — a silent production outage. The `pathToFileURL`
comparison works on every supported Node version.

Both behaviours were verified explicitly:

```bash
cd image-renderer && npm test          # imports the module without starting a server
PORT=3999 node index.js &              # starts the server normally
curl -s http://localhost:3999/health  # → {"status":"ok"}
```

### 9.3 `image-renderer/test.js` (new)

Six tests using the built-in `node:test` runner:

| Test | Purpose |
|---|---|
| `generateHTML returns an HTML string` | Basic contract |
| `renders the advisor label and score` | Label and score still render |
| `renders Challenging styling when outside the comfort range` | New label + violation markup |
| `renders multiple comfort range violations` | Several violations render |
| `does not render a comfort range section for legacy snapshots` | Backward compatibility |
| `escapeHtml escapes dangerous markup` | Escaping of `<`, `>`, `&`, quotes |

The legacy-snapshot test asserts the absence of the rendered body text
(`"Outside comfort range:"` / `"exceeds"`) rather than the absence of the CSS
class name, because the class name is always present in the embedded
stylesheet. An earlier version of this test asserted on the class name and
failed for that reason; the assertion was corrected, not the implementation.

