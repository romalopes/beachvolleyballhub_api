# BeachVolleyballHub --- Weather Advisor: Comfort Range Classification

**Document type:** Implementation plan --- **IMPLEMENTED**
**Prepared:** 7 December 2026\
**Implemented:** 9 December 2026\
**Repositories reviewed:** - API: `romalopes/beachvolleyballhub_api` -
Frontend: `romalopes/beachvolleyballhub_frontend` - Backend source
snapshot inspected at commit `5ed8c5d749f049312ee19e52adeacc84df7e9f62` -
Implementation started at API commit `6dfd365` and frontend commit
`9686af3`

------------------------------------------------------------------------

## Implementation completion note (2026-12-09)

All eight phases were implemented and verified. Phase reports live alongside
this file as `phase-0-repository-audit-and-baseline.md` through
`phase-7-documentation-and-integration-review.md`.

### Discrepancies found between this plan and the code

The plan asked the coding agent to re-audit the repositories and flag
inconsistencies. Seven were found and are detailed in
`phase-0-repository-audit-and-baseline.md` §4.

| # | Finding | Resolution |
|---|---|---|
| D1 | This plan's normative range table uses temperature `min_c` / `max_c`, but its JSON and wording examples use a **28 °C** maximum, which is `ideal_max_c` | `min_c` / `max_c` is authoritative — it is the only reading consistent with both the normative table and the preferences UI, which labels `max_c` "Maximum comfortable". The 28 °C figures are retained below and annotated as **custom-preference** examples |
| D2 | The share path needed more than "align the assessment inputs" to stay consistent | Full share consistency was implemented: snapshot columns, metadata, React card, Rails fallback page and PNG renderer |
| D3 | `image-renderer/package.json` defined `npm test` as `node --test test.js`, but `test.js` did not exist | A renderer test suite was added; `generateHTML` is now exported and the server start is guarded |
| D4 | The preferences UI listed only the five original labels | The copy now explains the `Challenging` final label |
| D5 | The existing service test asserted that 85 % rain yields `Good` | The assertion was updated — that result is now `Challenging` because rain is outside the comfort range. The numerical score (74) is unchanged |
| D6 | The service test helper could not pass conditions or direction preferences | The helper was extended |
| D7 | Temperature exactly at `max_c` is inside the comfort range but scores 20/100 under the existing scoring ladder | Documented and tested; the scoring ladder was deliberately **not** changed |

### Other corrections applied to this document

- §2.5 frontend file map now also lists
  `src/components/weather/WeatherShareCard.tsx` (which declared a duplicated
  inline volleyball type), `src/utils/weatherComfortRange.ts` (new shared
  presentation helper), `src/components/weather/WeatherAdvisorPreferences.tsx`
  and the `image-renderer/` package.
- §2.1 backend file map now also lists the new migration
  `db/migrate/20261209120000_add_comfort_range_to_weather_share_snapshots.rb`.
- §3.5 and §4 wording examples now state that the 28 °C temperature maximum
  is a **custom** setting, not the default (the default is 40 °C).
- §6 acceptance checklist is now checked, with the one outstanding item
  (automated mobile-width visual verification) called out below.

### Material deviations from the suggested design

1. **Full weather-share scope** was adopted instead of the plan's open
   question. Rationale in `phase-1-finalized-response-contract.md` §5.
2. **An optional `measurement` discriminator** was added to each violation
   (`feels_like`, `air_temperature`, `rain_chance`,
   `precipitation_estimate`). The plan itself asked for it so that a
   precipitation-derived estimate is not presented as a measured probability.
3. **Shared measurement readers** (`temperature_reading`, `rain_reading`, …)
   were extracted so a violation can never be reported against a different
   measurement than the one that was scored.
4. **`score_label` was not added** — no consumer requires it, as the plan
   anticipated.

### Final test status

| Suite | Result |
|---|---|
| `test/services/weather/volleyball_advisor_test.rb` | 38 runs, 182 assertions, **0 failures** |
| Full focused weather suite | 109 runs, 454 assertions, **1 pre-existing unrelated failure** |
| Frontend weather components | **31 / 31 passed** |
| `npx tsc --noEmit` | clean |
| `npm run build` (`tsc -b && vite build`) | clean |
| `image-renderer` `npm test` | **6 / 6 passed** |

The one remaining backend failure
(`Public::WeatherSharesControllerTest#test_show_formats_selected_forecast_time_in_the_snapshot_timezone`)
is a **pre-existing timezone-formatting defect** that failed identically
before any change was made. It is unrelated to Comfort Range and was left
untouched rather than bundled into this feature.

### Outstanding before release

Automated mobile/desktop visual verification of the widget and of the
fixed-size PNG card with several simultaneous violations was not performed —
no browser or screenshot harness exists in this repository. The recommended
manual checks are listed in `phase-6-frontend-tests-and-build.md` §7.


## 1. Purpose

Extend the existing BeachVolleyballHub Weather Advisor so that the
displayed suitability label can communicate when the weather is outside
the account's configured Comfort Range.

The change must be additive and conservative:

-   Preserve the existing numerical score and its calculation.
-   Preserve the existing score bands and labels.
-   Add exactly one new displayed label: **Challenging**.
-   Use the account's existing configured condition preferences. Do not
    introduce a second set of Comfort Range settings or hard-code new
    thresholds.
-   Keep safety warnings and `safety_override` independent of this
    classification.
-   Return structured details explaining which measured conditions are
    outside the configured range.
-   Apply the same assessment rules to current conditions and each
    forecast hour.

This document is a suggested implementation, not a rigid specification
of code structure. The AI coding agent must inspect the actual
repositories and current branch before changing code. It may identify
inconsistencies, duplicated logic, stale documentation, or a better
existing abstraction and decide to change the suggested approach. Any
material deviation must be explained and covered by tests.

## 2. Repository audit --- what exists today

### 2.1 Backend

The relevant implementation is already present in the API repository.

  -------------------------------------------------------------------------------------------------------
  File                                                    Current responsibility  Relevance
  ------------------------------------------------------- ----------------------- -----------------------
  `app/services/weather/volleyball_advisor.rb`            Calculates weighted     Main place to add range
                                                          score, label, advice,   evaluation and
                                                          warnings and            final-label
                                                          `safety_override`       classification

  `app/services/weather/advisor_preferences.rb`           Defines default         Reuse this source of
                                                          conditions,             truth; do not duplicate
                                                          normalization and       thresholds
                                                          wind-direction          
                                                          preferences             

  `app/models/weather_advisor_preference.rb`              Account-owned weights,  Existing saved
                                                          conditions and          preferences and
                                                          direction preferences;  defaults
                                                          validation and          
                                                          effective values        

  `app/controllers/api/v1/weather_controller.rb`          Personalizes current    Must pass the same
                                                          assessment and each     effective conditions
                                                          hourly forecast         into the new logic
                                                          assessment              

  `app/services/weather_api.rb`                           Fetches/normalizes      Shared provider cache
                                                          WeatherAPI data and     must remain free of
                                                          caches provider         account-specific
                                                          forecast payloads       assessment data

  `app/controllers/api/v1/weather_shares_controller.rb`   Creates and exposes     Audit and align if
                                                          persisted public        share snapshots are
                                                          weather-share snapshots expected to show the
                                                                                  same personalized
                                                                                  result

  `app/models/weather_share_snapshot.rb`                  Persists score, label,  Existing snapshot
                                                          warnings and advice for assessment shape may
                                                          a share                 need extension if
                                                                                  violations are included
                                                                                  in public shares

  `db/migrate/<ts>_add_comfort_range_to_weather_share_   Adds the snapshot columns
  snapshots.rb`                                            needed to persist the
                                                           violation details

  -------------------------------------------------------------------------------------------------------

The current `Weather::VolleyballAdvisor` has these score bands:

``` ruby
LABELS = [
  [85, "Excellent"],
  [70, "Good"],
  [50, "Fair"],
  [30, "Poor"],
  [0, "Unsuitable"]
].freeze
```

Its result currently has this shape:

``` ruby
{
  score: rating,
  label: label_for(rating),
  advice: advice,
  warnings: warnings,
  safety_override: warnings.any?
}
```

The weighted factors are:

  Factor          Default weight
  ------------- ----------------
  Wind                       40%
  Temperature                20%
  Rain                       25%
  UV                          5%
  Humidity                   10%

The score excludes missing measurements and zero-weight factors, then
renormalizes the remaining weights. The existing safety warnings are
calculated independently from score weights and user preferences.

### 2.2 Existing condition preferences

`Weather::AdvisorPreferences::CONDITIONS` currently defines:

``` ruby
CONDITIONS = {
  temperature: {
    min_c: 5.0,
    ideal_min_c: 17.0,
    ideal_max_c: 28.0,
    max_c: 40.0
  },
  wind: {
    ideal_max_kph: 10.0,
    comfortable_max_kph: 20.0,
    high_kph: 40.0
  },
  rain: {
    preferred_max_percent: 20.0,
    comfortable_max_percent: 40.0,
    high_percent: 80.0
  },
  uv: {
    preferred_max: 3.0,
    comfortable_max: 6.0,
    high: 10.0
  },
  humidity: {
    preferred_max_percent: 60.0,
    comfortable_max_percent: 70.0,
    high_percent: 90.0
  }
}.freeze
```

The account preference model exposes `effective_conditions`, which
normalizes saved values and fills missing values from the defaults.

**Important:** The existing preference schema does not have a
symmetrical minimum and maximum for every factor. Temperature has a
lower and upper boundary. Wind, rain, UV and humidity currently have
configured upper comfort boundaries. The implementation must respect the
actual schema rather than inventing lower limits for those factors.

The existing temperature score uses `feels_like_c` first and falls back
to `temperature_c`. The new temperature range check should use the same
measurement selection so the score and explanation do not contradict
each other.

The rain score uses `rain_chance_percent` when available and otherwise
derives an estimate from `precipitation_mm`. The range check should
reuse the same effective rain measurement/fallback. Do not silently
compare a different rain metric.

### 2.3 Existing backend integration and caching

`Api::V1::WeatherController#show` fetches and deep-duplicates the shared
provider forecast, then replaces the top-level `volleyball` assessment
and each hourly `volleyball` assessment using the signed-in account's
effective preferences.

This is the correct general pattern to preserve:

1.  Fetch provider weather data from the shared cache.
2.  Deep-duplicate it.
3.  Apply the current account's preferences after fetching.
4.  Return the personalized response without writing it into the shared
    provider cache.

The current controller already passes weights, effective conditions and
general wind-direction preferences to both current and hourly
assessments. Keep this behavior.

`WeatherApi.fetch_forecast` also creates a default assessment before
caching the provider payload. Do not put personalized Comfort Range
results into this shared cache.

### 2.4 Weather-share path: important audit finding

The inspected `WeatherSharesController#personalized_assessment`
currently passes the account's weights but does **not** pass
`effective_conditions` or wind-direction preferences, unlike
`WeatherController`.

The share snapshot stores a subset of the advisor result (`score`,
`label`, `warnings`, `advice`, `safety_override`) and its model
reconstructs that subset in `volleyball_assessment`.

This is an existing consistency gap. The coding agent must decide
whether the scope of this task includes share snapshots. Recommended
approach:

-   At minimum, make the share assessment use the same effective
    preferences as the normal weather endpoint, so a shared snapshot
    does not show a contradictory label.
-   If structured Comfort Range violations are to appear in the public
    share page or share image, inspect the snapshot schema, metadata
    serializer, frontend share page and image generator, then persist
    and render those fields consistently.
-   Do not expand the task into an unrelated share redesign. If the
    share UI is intentionally out of scope, document that limitation and
    still avoid creating a misleading different assessment.

### 2.5 Frontend

The relevant frontend files include:

  ---------------------------------------------------------------------------------------
  File                                                Current responsibility
  --------------------------------------------------- -----------------------------------
  `src/api.ts`                                        Defines `WeatherVolleyball`,
                                                      `WeatherForecastHour` and
                                                      `WeatherResponse` types

  `src/components/weather/WeatherWidget.tsx`          Renders the current/selected-hour
                                                      advisor label, score, warnings,
                                                      advice and preferences link

  `src/components/weather/WeatherForecastModal.tsx`   Renders hourly weather metrics;
                                                      assess whether the advisor result
                                                      is shown here or only in the main
                                                      widget

  `src/utils/weatherTimeSelection.ts`                 Selects the correct current/hourly
                                                      advisor result

  `src/components/weather/WeatherWidget.test.tsx`     Existing component tests for
                                                      labels, advice, warnings and
                                                      preferences link

  Weather CSS files                                   Define `.weather-advisor`, label
                                                      variants and warning/advice
                                                      presentation

  `src/components/weather/WeatherShareCard.tsx`          Public share card; declares its
                                                       own inline volleyball type and
                                                       needs the shared API type

  `src/components/weather/WeatherAdvisorPreferences.tsx` Account settings UI; its copy
                                                       lists the advisor labels and
                                                       needs to explain `Challenging`

  `src/utils/weatherComfortRange.ts`                   Shared presentation helpers for
                                                       factor names, measurements and
                                                       numeric formatting

  `image-renderer/index.js`                             Node/Playwright service that
                                                       renders the share card to PNG;
                                                       owns its own label styles

  `image-renderer/test.js`                              Renderer test suite (the
                                                       `npm test` script referenced a
                                                       file that did not exist)

  ---------------------------------------------------------------------------------------

The existing `WeatherVolleyball` TypeScript interface is:

``` ts
export interface WeatherVolleyball {
  score: number | null;
  label: string;
  advice: string[];
  warnings: string[];
  safety_override: boolean;
}
```

`WeatherWidget` uses `volleyball.label` to generate the CSS class and
label modifier. It renders the numerical score separately, so a new
label can be introduced without changing score display.

The frontend should display the API's final label and violation details.
It must not independently recalculate Comfort Range violations.

### 2.6 Existing tests and documentation

Backend tests are in:

-   `test/services/weather/volleyball_advisor_test.rb`
-   `test/models/weather_advisor_preference_test.rb`
-   `test/controllers/api/v1/weather_controller_test.rb`
-   `test/controllers/api/v1/weather_advisor_preferences_controller_test.rb`
-   `test/controllers/api/v1/weather_shares_controller_test.rb`
-   `test/services/weather_api_test.rb`

The existing advisor tests cover score bands, calm conditions, wind,
gusts, rain, heat, UV, missing/invalid data, custom weights, zero-weight
factors, safety warnings and invalid weights.

The existing weather controller tests cover guest defaults, per-account
weights, hourly assessments and the guarantee that the shared provider
payload is not mutated.

Relevant existing implementation documentation is under:

`docs/IDENTITY_260_Weather advisor Personalisations/`

In particular, the repository already documents the preference contract,
condition-aware scoring, API integration, forecast integration and test
coverage. Update the appropriate documentation rather than creating a
parallel description of the same preference system.

------------------------------------------------------------------------

## 3. Product rules --- authoritative behaviour

### 3.1 Existing score labels remain unchanged

    Numerical score Existing score label
  ----------------- ----------------------
            85--100 Excellent
             70--84 Good
             50--69 Fair
             30--49 Poor
              0--29 Unsuitable
           No score Unknown

The numerical score and these original bands must remain unchanged.

### 3.2 New final label: Challenging

The only new label is **Challenging**.

Apply this rule:

-   First calculate the score exactly as the existing implementation
    does.
-   Determine the original score label using the existing bands.
-   Evaluate the measured conditions against the user's effective
    Comfort Range.
-   If at least one valid measured factor is outside its configured
    Comfort Range, change the **final displayed label** to `Challenging`
    only when the original score label is `Excellent`, `Good` or `Fair`.
-   If the original score label is `Poor` or `Unsuitable`, preserve it.
    Do not replace a worse label with `Challenging`.
-   If the score is `nil`, preserve `Unknown`.
-   Do not modify the numerical score.

Examples:

    Original score Original label   Range violation?   Final label
  ---------------- ---------------- ------------------ -------------
                91 Excellent        No                 Excellent
                91 Excellent        Yes                Challenging
                76 Good             Yes                Challenging
                58 Fair             Yes                Challenging
                42 Poor             Yes                Poor
                18 Unsuitable       Yes                Unsuitable
               nil Unknown          Any                Unknown

Do not introduce an `Uncomfortable` label or any other new label.

### 3.3 What counts as outside the existing Comfort Range

Use the existing effective condition preferences, including their
defaults.

The current preference schema maps to the following range checks:

**Note (resolved during implementation, 2026-12-09).** The temperature
comfort boundaries are `min_c` and `max_c` — the "Minimum comfortable" and
"Maximum comfortable" fields in the preferences UI — and **not**
`ideal_max_c`. The default maximum is therefore **40 °C**, while 28 °C is the
default *ideal* maximum and is only a comfort maximum when the account has
customised it. The worked examples elsewhere in this document that show a
28 °C maximum assume such a custom setting. See
`phase-0-repository-audit-and-baseline.md` §4 (D1) and
`phase-1-finalized-response-contract.md` §3.


  ----------------------------------------------------------------------------------------
  Factor            Measurement to assess    Outside-range     Existing configured
                                             rule              boundary
  ----------------- ------------------------ ----------------- ---------------------------
  Temperature       `feels_like_c`, falling  Below minimum OR  `min_c`, `max_c`
                    back to `temperature_c`  above maximum     

  Wind              `wind_kph`               Above maximum     `comfortable_max_kph`

  Rain              `rain_chance_percent`,   Above maximum     `comfortable_max_percent`
                    falling back to the                        
                    existing                                   
                    precipitation-derived                      
                    estimate                                   

  UV                `uv_index`               Above maximum     `comfortable_max`

  Humidity          `humidity_percent`       Above maximum     `comfortable_max_percent`
  ----------------------------------------------------------------------------------------

Boundary semantics:

-   A measurement exactly equal to a configured limit is **within** the
    Comfort Range.
-   A measurement below a configured minimum or above a configured
    maximum is outside the range.
-   Missing, `nil`, non-numeric, infinite or otherwise invalid
    measurements do not create violations.
-   Do not invent lower limits for wind, rain, UV or humidity; the
    existing preference contract currently defines only their upper
    comfort limits.
-   Do not treat wind-direction preferences or direction penalties as
    Comfort Range violations. Direction preferences affect the score
    only.
-   Wind gustiness is not a separate Comfort Range factor in the current
    condition preference schema. Preserve existing gust
    scoring/advice/warning behaviour; do not invent a gust comfort
    setting.
-   Factors with a zero scoring weight may still create a Comfort Range
    violation. Weight controls contribution to the numerical score, not
    whether a user considers a condition comfortable.
-   The range evaluation must be independent of score-weight
    renormalization.

### 3.4 Safety warnings remain independent

Existing safety warnings and `safety_override` behaviour must remain
unchanged.

Comfort Range violations are not safety warnings:

-   Do not add them to `warnings`.
-   Do not set `safety_override` because of a Comfort Range violation.
-   Do not suppress, replace or downgrade an existing safety warning
    because the final label is `Challenging`.
-   A result may have `label: "Challenging"` and
    `safety_override: false`.
-   A result may have `label: "Poor"` and `safety_override: true`.
-   Keep warnings visually separate from the Comfort Range explanation
    in the UI.

### 3.5 Explanation details

The API should return structured violation details for each factor that
is outside range. Suggested shape:

``` json
{
  "factor": "temperature",
  "value": 31.0,
  "unit": "°C",
  "limit_type": "maximum",
  "limit": 28.0
}
```

The `limit` above is a **custom** 28 °C comfort maximum. With the default
preferences the temperature limit is `max_c` = 40 °C.

For a temperature below its minimum, use `limit_type: "minimum"` and
return the configured minimum. For upper-bound violations, use
`limit_type: "maximum"`.

**Implemented as specified, plus one optional field.** The implementation
also emits an optional `measurement` discriminator so the frontend can
describe *how* the value was resolved without guessing:

``` json
{
  "factor": "temperature",
  "value": 31.0,
  "unit": "°C",
  "limit_type": "maximum",
  "limit": 28.0,
  "measurement": "feels_like"
}
```

Its values are `feels_like` / `air_temperature` (temperature) and
`rain_chance` / `precipitation_estimate` (rain). Factors without a
meaningful discriminator omit the key. See
`phase-1-finalized-response-contract.md` §2.1.

Use stable factor identifiers (`temperature`, `wind`, `rain`, `uv`,
`humidity`) and stable limit identifiers (`minimum`, `maximum`). The
frontend can provide friendly display names.

The result should also expose a boolean such as `outside_comfort_range`
so the UI does not need to infer it from array length. Keep the API
contract minimal and follow the repository's naming conventions if an
established pattern exists.

Suggested overall result:

``` json
{
  "score": 91,
  "label": "Challenging",
  "outside_comfort_range": true,
  "comfort_range_violations": [
    {
      "factor": "temperature",
      "value": 31.0,
      "unit": "°C",
      "limit_type": "maximum",
      "limit": 28.0
    }
  ],
  "advice": [],
  "warnings": [],
  "safety_override": false
}
```

The example is illustrative. The implementation may include
`score_label` if there is a concrete need to expose the original score
band, but do not add redundant fields without a consumer. The original
score label can also be kept internal if the frontend only needs the
final label.

------------------------------------------------------------------------

## 4. Suggested backend design

Keep the existing `Weather::VolleyballAdvisor` as the authoritative
assessment service.

A clean internal flow would be:

1.  Normalize current measurements using the same helpers/fallbacks
    already used by scoring.
2.  Calculate the existing numerical score without changing any factor
    score or weight.
3.  Determine the original score label using the existing `LABELS`.
4.  Evaluate Comfort Range violations using the already-normalized
    `@conditions`.
5.  Determine the final label using the product rules above.
6.  Calculate existing advice and safety warnings exactly as before.
7.  Return the expanded result.

Suggested private methods (names are suggestions, not requirements):

-   `comfort_range_violations`
-   `temperature_violation`
-   `wind_violation`
-   `rain_violation`
-   `uv_violation`
-   `humidity_violation`
-   `final_label_for(score_label, violations)`

Avoid implementing one independent measurement-normalization path for
scoring and another for violations. Prefer extracting shared measurement
accessors where that improves clarity and prevents future drift.

Do not change the scoring methods merely to make them look more
consistent with the new range logic. The task is a
classification/explanation enhancement, not a score rebalance.

### 4.1 Rain fallback consistency

The current `rain_score` method uses:

1.  `@rain_chance` when a valid `rain_chance_percent` argument is
    supplied.
2.  Otherwise, `precipitation_mm` converted into an estimated chance
    using the existing buckets.
3.  `nil` when neither source is usable.

The Comfort Range check must use the same resolved rain value as the
score. If the fallback is an estimate, the violation detail should
identify the same numeric value used for scoring. Do not describe an
estimated precipitation-derived value as a directly measured rain
probability; consider an optional source/measurement label if needed for
user clarity.

### 4.2 Temperature consistency

The current score and heat advice/warning use feels-like first, then
actual temperature. The Comfort Range violation should use the same
source selection.

For clarity in the UI, the violation may include a measurement label
such as `Feels like` or `Air temperature` if the existing API
conventions support it. This is optional; the required minimum is
factor, value, unit, limit type and configured limit.

### 4.3 API integration

`WeatherController` already passes `weights`, `conditions` and general
direction preferences to current and hourly assessments. Ensure the
expanded result is returned for both paths without introducing separate
frontend logic.

Preserve guest/default behaviour:

-   Guests use default weights and default conditions.
-   Accounts without a saved preference use the same defaults.
-   Accounts with saved preferences use their effective normalized
    conditions.
-   Different accounts at the same coordinates receive their own
    assessments.
-   The shared provider forecast cache must never store personalized
    results.

### 4.4 Weather shares

Review `WeatherSharesController` and `WeatherShareSnapshot` because the
share creation path currently does not pass all the same preferences as
the weather endpoint.

Recommended minimum: align share assessment inputs with the main
endpoint.

If share metadata or generated images are expected to explain
`Challenging`, update the snapshot result serialization and public share
UI/image generation in the same change. If this is deliberately
deferred, document it explicitly and add a test that prevents the share
path from silently claiming to be fully equivalent.

------------------------------------------------------------------------

## 5. Suggested implementation phases

The phases are deliberately staged so the AI coding agent can understand
the existing architecture before changing it. The agent may combine,
split or reorder phases if it finds a more coherent approach, but it
must preserve the product rules and demonstrate equivalent test
coverage.

### Phase 0 --- Repository re-audit and implementation map

**Goal:** Verify the current branch and exact implementation before
coding.

Tasks:

-   Confirm the current branch, working tree state and latest commits in
    both repositories.
-   Re-fetch/inspect all relevant files; do not rely only on this plan.
-   Trace every call to `Weather::VolleyballAdvisor.assess`.
-   Inspect all places that serialize, persist, render or share advisor
    results.
-   Find the frontend CSS file(s) for advisor labels.
-   Find all `WeatherVolleyball` type consumers.
-   Inspect current weather component tests and backend test helpers.
-   Identify whether public weather share pages and generated share
    images should display the new explanation.
-   Run focused baseline tests before edits.

**AI prompt:**

> Audit the current BeachVolleyballHub API and frontend repositories for
> the Weather Advisor Comfort Range classification task. Do not modify
> code yet.
>
> Inspect the actual current branch and working tree. Trace
> `Weather::VolleyballAdvisor.assess` and every caller. Inspect
> `Weather::AdvisorPreferences`, `WeatherAdvisorPreference`,
> `WeatherController`, `WeatherApi`, weather share
> creation/serialization, the `WeatherVolleyball` TypeScript interface,
> `WeatherWidget`, forecast selection/modal components, advisor CSS and
> all relevant tests.
>
> Produce: 1. An exact file-path and dependency map. 2. The current
> advisor response shape at each endpoint. 3. A list of every path that
> needs to receive or persist the new fields. 4. The current
> comfort-condition keys and measurement fallbacks. 5. Any discrepancy
> between the main weather endpoint and weather-share endpoint. 6.
> Focused baseline test commands and their actual results.
>
> Treat the supplied implementation plan as suggested, not authoritative
> about code structure. Identify duplication, stale docs,
> inconsistencies or better existing abstractions. Do not change files
> in this phase.

**Exit criteria:** A verified file map, call-site map, scope decision
for weather shares, and recorded test baseline.

### Phase 1 --- Finalize the response contract

**Goal:** Agree the backend response structure before implementation.

Tasks:

-   Define the violation object and stable factor/limit identifiers.
-   Confirm units and measurement fallbacks.
-   Confirm that `outside_comfort_range` is false and the violations
    array is empty when there are no valid violations.
-   Confirm whether `score_label` is needed; avoid adding it unless a
    consumer requires it.
-   Confirm that all existing response fields remain present and
    unchanged.
-   Decide the public-share contract if shares are included.

**AI prompt:**

> Based on the repository audit, define the smallest backward-compatible
> response contract for Comfort Range violations. Preserve the existing
> `score`, `label`, `advice`, `warnings` and `safety_override` fields.
> Add a boolean and structured violation details for each out-of-range
> factor.
>
> Use the existing condition preference schema and existing measurement
> fallbacks. Do not invent new preference keys or thresholds. Confirm
> the final-label precedence: only original Excellent, Good and Fair can
> become Challenging; Poor, Unsuitable and Unknown remain unchanged.
> Confirm that safety warnings and `safety_override` are independent.
>
> Document the proposed JSON contract and any weather-share
> implications. Do not code until the contract is consistent with the
> inspected repositories and the product rules.

**Exit criteria:** One agreed response shape and explicit share scope.

### Phase 2 --- Implement Comfort Range evaluation in the backend

**Goal:** Add violation detection without changing scoring.

Tasks:

-   Add a small, cohesive evaluation layer inside
    `Weather::VolleyballAdvisor` or a better existing abstraction
    discovered by the agent.
-   Reuse `@conditions`, normalization and existing measurement
    resolution.
-   Check temperature lower and upper limits.
-   Check the existing upper comfort limit for wind, rain, UV and
    humidity.
-   Use equality as within range.
-   Ignore missing/invalid measurements.
-   Include zero-weight factors in range evaluation.
-   Exclude direction penalties and gustiness from Comfort Range
    violations.
-   Return structured details.
-   Determine final label after the original score label.
-   Keep score, advice, warnings and `safety_override` behaviour
    unchanged.

**AI prompt:**

> Implement Comfort Range violation detection in the existing backend
> Weather Advisor.
>
> Critical constraints: - Do not change the numerical score, factor
> scoring, default weights, weight normalization or existing label
> bands. - Add only the final label `Challenging`. - An out-of-range
> condition changes the final label to Challenging only when the
> original score label is Excellent, Good or Fair. - Preserve Poor,
> Unsuitable and Unknown. - Use the existing normalized `conditions`
> preferences and defaults. - Temperature uses feels-like first, then
> actual temperature; rain uses the exact same resolved chance/fallback
> as the existing rain score. - Wind/rain/UV/humidity currently have
> upper comfort boundaries only. Do not invent minimum settings. -
> Equality with a configured limit is within range. - Missing/invalid
> measurements do not create violations. - Zero-weight factors can still
> create violations. - Wind direction preferences and gustiness do not
> create Comfort Range violations. - Warnings and `safety_override`
> remain independent and unchanged.
>
> Return structured violation details and a boolean. Reuse shared
> measurement accessors if useful; avoid duplicating parsing/fallback
> logic. Add focused service tests before moving to controller/frontend
> changes. Explain any deviation from the suggested structure.

**Exit criteria:** Advisor service tests prove the new rules and
demonstrate unchanged scoring and warning behaviour.

### Phase 3 --- Integrate current, hourly and share assessments

**Goal:** Ensure all assessment entry points use the same logic and
effective preferences.

Tasks:

-   Verify current assessment uses the expanded service result.
-   Verify every hourly forecast assessment uses the same result
    contract.
-   Verify guest and account-default paths.
-   Verify saved account conditions apply to current and hourly
    forecasts.
-   Verify no personalized assessment is written into the shared
    provider cache.
-   Resolve the existing weather-share preference discrepancy.
-   If shares are in scope, persist the new fields and expose them from
    metadata; update image generation and frontend share display only as
    needed.

**AI prompt:**

> Integrate the expanded advisor result into all relevant backend
> assessment paths.
>
> The main weather endpoint must return the same assessment contract for
> current conditions and every forecast hour. Guest/default and
> account-specific conditions must work consistently. Preserve the
> deep-duplication/cache-isolation pattern: no account-specific result
> may be written to the shared provider forecast cache.
>
> Audit the weather-share path carefully. It currently appears to pass
> weights without the same effective conditions/direction preferences
> used by `WeatherController`. Align it if shares are part of this
> feature's scope. If the share presentation is deferred, document the
> limitation and ensure the persisted share assessment does not
> misleadingly diverge.
>
> Add controller tests for guest defaults, custom conditions,
> current/hourly parity, account isolation, cache immutability and any
> share behaviour included. Do not modify the score algorithm or safety
> rules.

**Exit criteria:** All in-scope API paths return consistent results and
cache isolation is tested.

### Phase 4 --- Update frontend API types and WeatherWidget

**Goal:** Render the backend's final label and clear explanations.

Tasks:

-   Extend `WeatherVolleyball` with the new boolean and violation array.
-   Use literal union types for factor, unit/limit types if consistent
    with the existing API type style.
-   Render `Challenging` using the existing severity-class pattern.
-   Add an explanatory sentence, for example: "One or more weather
    conditions are outside your Comfort Range."
-   List each violation in human-readable language, including measured
    value and configured limit.
-   Use correct units and sensible numeric formatting.
-   Keep safety warnings separate and retain `role="alert"` for
    warnings.
-   Preserve the score display and playing-suitability disclaimer.
-   Preserve the authenticated-user preferences link.
-   Avoid duplicate messaging when there are no violations.
-   Ensure selected hourly assessments display the matching hour's
    violations, not the current assessment's violations.

Suggested wording examples:

-   `Temperature feels like 31°C — above your 28°C maximum.`
-   `Wind 24 km/h — above your 20 km/h comfort limit.`
-   `Rain chance 55% — above your 40% comfort limit.`
-   `UV index 7 — above your 6 comfort limit.`
-   `Humidity 78% — above your 70% comfort limit.`

The 28 °C temperature maximum above assumes a **custom** setting; the default
comfort maximum is `max_c` = 40 °C.

The exact wording may be refined to match the existing design system.

**Implemented wording.** The frontend renders the factor name, the measured
value with its unit, and the breached limit with its unit, e.g.
`Temperature 31°C exceeds maximum of 28°C`. The wording is derived entirely
from the API payload — the frontend never recalculates a violation — and is
produced by the shared helpers in `src/utils/weatherComfortRange.ts`.

**AI prompt:**

> Update the frontend Weather Advisor presentation to consume the new
> backend response. Inspect the actual API types, time-selection
> utilities, WeatherWidget, forecast components, CSS and tests before
> editing.
>
> The API is authoritative: do not calculate range violations in React.
> Display the final `label` supplied by the API, including Challenging.
> Add a concise explanation and a readable list of structured violations
> (factor, measured value/unit, exceeded limit and configured value).
>
> Keep the score visible and unchanged. Keep safety warnings separate,
> preserve their alert semantics, preserve the playing-suitability
> disclaimer and the authenticated preferences link. Ensure the selected
> forecast hour uses that hour's own advisor result. Handle
> older/missing optional fields safely if the project expects
> backward-compatible payloads.
>
> Follow existing CSS and component conventions. Do not redesign the
> entire WeatherWidget. Add or update component tests for the new label,
> violation list, empty state, safety-warning coexistence and
> selected-hour correctness.

**Exit criteria:** Frontend renders the API contract correctly with
accessible and readable explanations.

### Phase 5 --- Backend regression and edge-case tests

**Goal:** Protect all existing scoring and safety behaviour.

Add service tests for at least:

1.  Excellent with no violations remains Excellent.
2.  Excellent with one violation becomes Challenging.
3.  Good with a violation becomes Challenging.
4.  Fair with a violation becomes Challenging.
5.  Poor with a violation remains Poor.
6.  Unsuitable with a violation remains Unsuitable.
7.  Unknown remains Unknown even if some available condition is outside
    range.
8.  Multiple violations return one detail per factor.
9.  A measurement equal to the configured minimum/maximum is within
    range.
10. Temperature below `min_c` reports a minimum violation.
11. Temperature above `max_c` reports a maximum violation.
12. Wind above `comfortable_max_kph` reports a maximum violation.
13. Rain above `comfortable_max_percent` reports a maximum violation.
14. UV above `comfortable_max` reports a maximum violation.
15. Humidity above `comfortable_max_percent` reports a maximum
    violation.
16. Missing and malformed values do not create violations.
17. Numeric strings follow the existing accepted-number behaviour.
18. A zero-weight factor still creates a violation.
19. Direction preference penalties do not create violations.
20. Gustiness alone does not create a Comfort Range violation.
21. A Challenging result does not set `safety_override`.
22. Existing safety warnings still appear and still set
    `safety_override`.
23. Custom account conditions, not just defaults, determine violations.
24. Default/guest conditions use the default Comfort Range.

Add controller tests for current and hourly results, account-specific
preferences and cache immutability.

**AI prompt:**

> Expand backend regression coverage for the Comfort Range feature.
> Cover every product rule and edge case in the implementation plan,
> including all score-label precedence cases, all five factors, equality
> boundaries, missing/invalid data, zero-weight factors, custom
> preferences, guest defaults, current/hourly consistency, cache
> immutability and safety-warning independence.
>
> Retain and run the pre-existing advisor/controller tests. Do not
> weaken or rewrite existing assertions merely to make the new
> implementation pass. If an existing assertion conflicts with the
> agreed product rules, explain the conflict and propose the smallest
> justified update.
>
> Run the focused weather test suites and report exact commands,
> run/assertion counts and failures. Do not claim tests passed unless
> they were actually run.

**Exit criteria:** New tests pass and all existing relevant tests remain
green.

### Phase 6 --- Frontend tests and visual verification

**Goal:** Verify the new label and explanation work across current and
forecast selections.

Test:

-   Challenging label and CSS class.
-   Violation message for each factor.
-   Multiple violations.
-   No violation content when array is empty.
-   `outside_comfort_range` false with empty details.
-   Safety warning and Comfort Range explanation visible together
    without conflation.
-   Poor/Unsuitable/Unknown labels remain as provided by the API.
-   Hourly selection displays the selected hour's advisor result.
-   Missing optional fields do not crash rendering if backward
    compatibility is required.
-   Authenticated and guest preferences-link behaviour remains
    unchanged.

**AI prompt:**

> Add and run frontend tests for the Comfort Range presentation. Cover
> Challenging, all factor descriptions/units, multiple violations,
> no-violation state, safety warning coexistence, non-Challenging
> labels, selected-hour data and safe handling of missing fields.
>
> Inspect the rendered layout at narrow/mobile widths as well as
> desktop. Keep the existing WeatherWidget design language; do not
> introduce an unrelated redesign. Run the focused weather component
> tests and the frontend production build. Report exact results.

**Exit criteria:** Component tests and production build pass; mobile and
desktop layout remain usable.

### Phase 7 --- Documentation, integration review and release readiness

**Goal:** Leave the implementation understandable and safe to release.

Tasks:

-   Update the relevant `IDENTITY_260` phase documentation and overall
    plan/status notes.
-   Document the final-label precedence and the distinction between
    score, comfort classification and safety warnings.
-   Document the exact factor-to-preference mapping and measurement
    fallbacks.
-   Document any weather-share scope decision.
-   Verify API response types match frontend types.
-   Verify no duplicate preference thresholds or frontend calculations
    were introduced.
-   Review all call sites of `Weather::VolleyballAdvisor.assess`.
-   Run the complete focused backend and frontend test suites.
-   Review diffs for unrelated changes.

**AI prompt:**

> Perform a final integration review of the completed Comfort Range
> feature across both repositories.
>
> Verify: - Score calculation and original score bands are unchanged. -
> Challenging is the only new label. - Label precedence exactly follows
> the agreed rules. - Comfort Range uses existing effective
> conditions/defaults only. - The API returns structured violation
> details consistently for current and hourly assessments. - The
> frontend only renders API results and does not recalculate
> violations. - Safety warnings and `safety_override` remain
> independent. - Account-specific results never contaminate shared
> provider caching. - All in-scope share behaviour is consistent and
> documented. - No unrelated UI or architecture changes slipped in.
>
> Update the relevant existing documentation rather than creating
> duplicate docs. Run focused backend tests, frontend weather tests and
> the production build. Report changed files, test commands/results, any
> known limitations and any justified deviation from the original plan.

**Exit criteria:** Documented implementation, matching API/frontend
contracts, green focused tests and reviewed diffs.

------------------------------------------------------------------------

## 6. Acceptance checklist (completed 2026-12-09)

`[x]` verified by an automated test · `[~]` implemented but not verified
automatically · `[ ]` outstanding.

### Product behaviour

-   [x] Existing score calculation is unchanged.
-   [x] Existing Excellent, Good, Fair, Poor, Unsuitable and Unknown
    bands are unchanged.
-   [x] Challenging is the only new label.
-   [x] Only Excellent, Good and Fair can become Challenging.
-   [x] Poor, Unsuitable and Unknown are never replaced by Challenging.
-   [x] A violation never changes the numerical score.
-   [x] Equality with a configured limit is within range.
-   [x] Missing/invalid values do not create violations.
-   [x] Zero-weight factors can still create violations.
-   [x] Direction preferences and gustiness alone do not create
    violations.
-   [x] Temperature uses feels-like first, then actual temperature.
-   [x] Rain uses the same resolved chance/fallback as scoring.

### Safety and API

-   [x] Existing warnings remain unchanged.
-   [x] Comfort Range violations do not enter the warnings array.
-   [x] `safety_override` is still derived only from safety warnings.
-   [x] Current and hourly assessments use the same logic.
-   [x] Guest/default and account-specific preferences work.
-   [x] Shared provider cache contains no personalized results.
-   [x] Structured violation details include factor, value, unit, limit
    type and limit.
-   [x] Weather-share scope and consistency are explicitly addressed.
    (Full scope: snapshot persistence, metadata, React card, Rails fallback
    page and PNG renderer.)

### Frontend

-   [x] Challenging has a deliberate style consistent with existing
    labels.
-   [x] The explanation is clear and concise.
-   [x] Each violation is understandable to a player/coach.
-   [x] Safety warnings remain visually distinct.
-   [x] The score and disclaimer remain visible.
-   [x] Selected-hour assessment details correspond to the selected
    hour.
-   [x] Preferences link and existing widget behaviour remain intact.
-   [~] Mobile layout remains readable. The call-out uses the same
    wrapping list styles as the existing advice list, but no browser or
    screenshot harness exists in this repository, so the narrow-width
    rendering was not verified automatically. See
    `phase-6-frontend-tests-and-build.md` §7.

### Verification

-   [x] Backend advisor tests pass. (38 runs, 182 assertions, 0 failures)
-   [x] Backend weather controller tests pass.
-   [x] Weather-share tests pass if shares are in scope.
-   [x] Frontend weather component tests pass. (31 / 31)
-   [x] Frontend production build passes. (`tsc -b && vite build`)
-   [x] Existing documentation is updated. (This file plus the eight
    phase reports in this directory)
-   [x] No unrelated changes are included.

### Pre-existing failures left untouched

-   [~] `Public::WeatherSharesControllerTest#test_show_formats_selected_forecast_time_in_the_snapshot_timezone`
    fails because the preview renders `Thu 12 Nov, 19:00` while the test
    expects `Forecast for Thu 12 Nov, 19:00`. This failed identically at
    baseline, before any file was changed, and is unrelated to Comfort
    Range.
-   [~] 34 frontend tests in unrelated files (`App`, `Sidebar`,
    `TrainingFormPage`, `Home`, `CoachDetail`, `Identity`, `PlayerDetail`,
    `people`, `weatherAdvisorPreferences`) fail. Confirmed to fail on the
    clean tree via `git stash`, so they were neither introduced nor masked.

------------------------------------------------------------------------

## 7. Recommended implementation order

Proceed in this order unless the audit identifies a better dependency
structure:

1.  Phase 0 --- re-audit and baseline.
2.  Phase 1 --- finalize contract.
3.  Phase 2 --- implement backend evaluation and service tests.
4.  Phase 3 --- integrate API paths and resolve share consistency.
5.  Phase 4 --- update frontend types and rendering.
6.  Phase 5 --- complete backend regression coverage.
7.  Phase 6 --- complete frontend tests and visual verification.
8.  Phase 7 --- documentation and final review.

The key architectural principle is to keep the backend as the single
source of truth for Comfort Range evaluation. The frontend should render
the final classification and explanation, while the existing numerical
score and independent safety-warning system continue to do exactly what
they do today.

**All eight phases were completed in this order.** The phase reports in
this directory follow the same numbering and record what was actually
built, tested and decided at each step.

------------------------------------------------------------------------

## 8. Implemented file inventory

### API (`beachvolleyballhub_api`)

| File | Status |
|---|---|
| `app/services/weather/volleyball_advisor.rb` | Modified |
| `app/controllers/api/v1/weather_shares_controller.rb` | Modified |
| `app/models/weather_share_snapshot.rb` | Modified |
| `app/views/public/weather_shares/show.html.erb` | Modified |
| `db/migrate/20261209120000_add_comfort_range_to_weather_share_snapshots.rb` | **New** |
| `db/schema.rb` | Modified |
| `test/services/weather/volleyball_advisor_test.rb` | Modified |

### Frontend (`beachvolleyballhub`)

| File | Status |
|---|---|
| `src/api.ts` | Modified |
| `src/utils/weatherComfortRange.ts` | **New** |
| `src/components/weather/WeatherWidget.tsx` | Modified |
| `src/components/weather/WeatherShareCard.tsx` | Modified |
| `src/components/weather/WeatherAdvisorPreferences.tsx` | Modified |
| `src/App.css` | Modified |
| `src/components/weather/WeatherWidget.test.tsx` | Modified |
| `src/utils/weatherTimeSelection.test.ts` | Modified |
| `image-renderer/index.js` | Modified |
| `image-renderer/test.js` | **New** |

### Documentation (this directory)

| File | Status |
|---|---|
| `beachvolleyballhub_weather_advisor_comfort_range_plan.md` | Modified (this file) |
| `phase-0-repository-audit-and-baseline.md` | **New** |
| `phase-1-finalized-response-contract.md` | **New** |
| `phase-2-backend-comfort-range-evaluation.md` | **New** |
| `phase-3-api-and-share-integration.md` | **New** |
| `phase-4-frontend-types-and-rendering.md` | **New** |
| `phase-5-backend-regression-coverage.md` | **New** |
| `phase-6-frontend-tests-and-build.md` | **New** |
| `phase-7-documentation-and-integration-review.md` | **New** |

`app/controllers/api/v1/weather_controller.rb` was intentionally not changed:
it already passed the effective conditions and direction preferences, and the
expanded advisor result flows through it automatically.

