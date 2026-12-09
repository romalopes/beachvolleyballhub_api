# BeachVolleyballHub — Unified Tournament & Training Calendar

**Plan date:** 8 December 2026  
**Status:** Suggested implementation plan — inspect the current code before treating any proposal as final.  
**Repository:** `romalopes/beachvolleyballhub_frontend` (React, TypeScript, Vite)  
**Related API repository:** `romalopes/beachvolleyballhub_api` (Rails API)  
**Phase documentation:** [`phases/README.md`](./phases/README.md) — one `.md` per phase (00–07) with a status tracker, actual repo touchpoints, tests and deviations. Phase 0 records the verification of this plan against the current code and the pre-implementation baseline.

## 1. Purpose

Improve the calendar experience across four existing frontend routes so users can see **tournaments and training sessions together** in a compact, elegant calendar, without allowing the calendar to dominate the page.

Routes in scope:

| Route | Intended role in the unified calendar |
|---|---|
| `/` | Home dashboard: compact overview of tournaments and training near the user's selected/current location, with the existing local-event and personal-event filters retained. |
| `/tournaments` | Tournament directory: retain tournament discovery and its existing filters, but show training sessions in the calendar view as well. |
| `/training?view=calendar` | Training directory: retain training management/discovery and its existing filters, but show tournaments in the calendar view as well. |
| `/schedule` | Combined schedule: show training and tournaments in one chronological calendar/agenda, including a useful personal-schedule filter. |

The central UX decision is to combine:

1. **A compact monthly calendar grid** showing dates and small event indicators only.
2. **A scrollable agenda below the grid** showing all relevant events in the displayed month, grouped by date.

The calendar grid is an overview and date selector. The agenda is where users read event names, times, locations and other details. Do not put full event titles or large event cards inside the calendar cells.

## 2. Important implementation instruction

This document is a **suggested implementation plan, not a rigid technical specification**.

The AI coding agent must inspect the current frontend and API repositories, the current branch, existing tests, and the real behaviour of all four routes before changing code. It must:

- Identify existing components, hooks, utilities, styles, API methods and tests that already solve part of the problem.
- Look for duplication and inconsistencies, including code that may have changed since this plan was written.
- Prefer extending or extracting existing functionality over creating parallel implementations.
- Change the proposed architecture when the actual codebase provides a cleaner, safer or simpler solution.
- Avoid unnecessary backend changes, database migrations, new dependencies and large visual redesigns.
- Preserve existing page-specific functionality, filters, permissions, URLs and navigation unless a deliberate change is justified and documented.
- Explain important deviations from this plan and why they are better.

Do not assume every file or component named below must be created. Names are suggestions. Reuse existing equivalents where appropriate.

## 3. Current implementation findings

These findings were checked against the frontend repository's `main` branch on 8 December 2026. Re-check them before implementation because the branch may have changed.

### 3.1 Home — `/`

Relevant files:

- `src/pages/Home.tsx`
- `src/components/home/UpcomingAgenda.tsx`
- `src/components/calendar/CalendarGrid.tsx`
- `src/components/calendar/CalendarEvent.tsx`
- `src/components/calendar/CalendarToolbar.tsx`
- `src/utils/calendar.ts`
- `src/utils/tournaments.ts`

Current behaviour and reusable work:

- `Home.tsx` already requests training sessions and tournaments together for the visible period.
- It uses `api.trainingSessions(...)` and `fetchAllTournamentPages(...)`.
- It already supports `showMyTraining`, `showMyTournaments`, a 25 km local-event radius filter, month/week navigation and a detected/searched location.
- `UpcomingAgenda` already normalises the two event types sufficiently to render both in one shared grid.
- The Home agenda currently defaults to week view (`agendaRange` starts as `"week"`).
- The current `CalendarGrid` renders event cards inside calendar date cells. That is more content than the proposed compact calendar should display.
- `UpcomingAgenda` currently groups each tournament by its start date for its event list; it does not fully use the existing multi-day `tournamentsByDay` logic for marking every date of a tournament.

Recommendation: evolve or replace the internals of `UpcomingAgenda` so the Home page uses the same compact-month-plus-agenda component as the other routes. Keep its existing location and personal-event filtering behaviour.

### 3.2 Tournaments — `/tournaments`

Relevant files:

- `src/pages/Tournaments.tsx`
- `src/hooks/useTournaments.ts`
- `src/components/TournamentFilterForm.tsx`
- `src/components/calendar/CalendarGrid.tsx`
- `src/components/calendar/CalendarEvent.tsx`
- `src/components/calendar/CalendarToolbar.tsx`
- `src/utils/tournaments.ts`

Current behaviour and reusable work:

- Calendar and list modes are URL-backed. Calendar is the default unless `view=list` is present.
- The calendar currently renders tournaments only.
- The page has a tournament-specific filter form, organisation options, relationship filters and month/week navigation.
- `tournamentsByDay(...)` and `tournamentDayKeys(...)` already account for multi-day tournament dates in the tournament's declared timezone.
- Tournament retrieval goes through `useTournaments("all", rangeFilters)`.

Recommendation: in calendar mode, combine the filtered tournament results with training-session results. The tournament list mode can remain tournament-only so the page continues to work as a tournament directory. Make the event-type scope clear in the UI.

### 3.3 Training — `/training?view=calendar`

Relevant files:

- `src/pages/Training.tsx`
- `src/components/training/TrainingCalendarGrid.tsx`
- `src/components/training/TrainingFilterForm.tsx`
- `src/components/calendar/CalendarGrid.tsx`
- `src/components/calendar/CalendarEvent.tsx`
- `src/components/calendar/CalendarToolbar.tsx`
- `src/utils/training.ts`

Current behaviour and reusable work:

- The Training page supports list and calendar views using `view=list|calendar`.
- It supports month/week range, cursor, status, `mine`, training-series and organisation filters in URL search parameters.
- The calendar currently renders training sessions only through `TrainingCalendarGrid`.
- The list mode is a training-specific grouped-week list.

Recommendation: in calendar mode, combine filtered training sessions with tournament results. Keep the list mode training-specific unless the product owner later decides that the list should also become a combined agenda. Existing training filters must continue to affect training records only.

### 3.4 Schedule — `/schedule`

Relevant file:

- `src/pages/Schedule.tsx`

Current behaviour:

- This page currently shows a chronological list of training sessions only.
- It has a `My schedule only` checkbox that sends `mine` to `api.trainingSessions(...)`.
- It has no monthly calendar grid, no tournament query and no shared calendar toolbar.

Recommendation: turn this into the clearest combined schedule destination. Add the compact month grid and scrollable mixed-event agenda. Preserve the personal-schedule idea, but apply it consistently to training and tournament participation.

### 3.5 Shared utilities and API behaviour

Frontend:

- `src/utils/calendar.ts` provides month/week date calculations and local ISO-date helpers.
- `src/utils/tournaments.ts` provides `fetchAllTournamentPages`, `tournamentsByDay`, `tournamentDayKeys` and timezone-aware tournament date helpers.
- `src/components/calendar/CalendarGrid.tsx`, `CalendarEvent.tsx` and `CalendarToolbar.tsx` are existing reusable calendar primitives.
- `UpcomingAgenda` already demonstrates rendering both `TrainingSession` and `Tournament` records together.

API behaviour checked during planning:

- Tournament calendar queries support overlap with the requested interval; do not implement a start-date-only query that accidentally misses a tournament already in progress at the beginning of the month.
- Tournament `mine` means tournaments in which the current account participates (the legacy participating filter). Relationship filters can distinguish created, participating and following; do not treat following as participation unless explicitly requested.
- Training-session `mine` means sessions the current player participates in.
- Tournament index results are paginated. The existing `fetchAllTournamentPages(...)` helper retrieves all result pages (the frontend uses a page size of 100). A calendar must not silently display only the first page.
- Training session date queries currently use `starts_at_from` and `starts_at_to`; check the current controller/query implementation before relying on these semantics for any new range behaviour.

**Expected scope:** primarily frontend work. Do not change the Rails API or database unless the audit proves that an existing endpoint cannot provide the required information or correct range semantics.

## 4. Target user experience

### 4.1 Default month state — no date selected

When a calendar is opened:

- Show the current month by default, unless the route already contains a valid month/cursor value.
- Do not preselect today's date. Today can have a subtle visual marker, but it is not the active date filter.
- Show all events matching the page's active filters that belong to, or overlap, the displayed month.
- Group the agenda chronologically by date.
- Show the total number of visible events in the agenda heading or status line.
- The agenda title should be clear, for example: **December 2026 events** or **December 2026 — 8 events**.

The initial state is therefore a month overview plus a scrollable list of all tournaments and training sessions for that month.

### 4.2 Selecting a date

When a user selects a date in the month grid:

- Highlight that date using the existing black/white visual language.
- Filter the agenda to events occurring on that date.
- Update the heading to the selected date, for example **Saturday, 12 December**.
- Show an event count for that date.
- Keep the month grid visible and unchanged apart from the selection styling.

Clicking the already-selected date again clears the selection and restores all events for the month.

Provide an explicit **View all** or **Show all December events** action when a date is selected. It must clear the date selection, not navigate away.

For date matching:

- A training session belongs to the local calendar date of its start time unless the actual data model specifies a different display timezone.
- A tournament must be matched using its declared IANA timezone and its full date range. A multi-day tournament should appear when any of its tournament-local dates match the selected date.
- Avoid converting dates to UTC strings and then comparing them as local dates. Reuse the established timezone-aware tournament helpers where appropriate.

### 4.3 Month navigation

Provide:

- Previous month.
- Next month.
- Today.

When the user changes month:

- Load the events for the new month.
- Clear the selected date so the new month initially displays all its events.
- Update month title and date indicators.
- Keep page-specific filters intact.

The calendar should be month-first. Existing week-range controls and URL parameters must be reviewed carefully. Do not remove existing URL behaviour without checking bookmarks, navigation links and tests. The proposed compact calendar does not require a separate week grid, but a week mode may be retained if it provides real value and can coexist without complicating the default design.

### 4.4 Compact calendar grid

The grid should:

- Have seven weekday columns and a conventional month layout.
- Display only the date number and small event indicators.
- Use small dots or similarly restrained markers; do not show event titles inside the cells.
- Visually distinguish training from tournaments without depending on colour alone. Small type-specific symbols, shapes or accessible labels are possible. Follow the current system's black/white visual identity.
- Indicate multiple events without creating clutter. A small count or a restrained cluster of markers is preferable to rendering each event as a card.
- Distinguish dates outside the current month subtly.
- Highlight today subtly and the selected date more clearly.
- Provide accessible names/labels that communicate the date and event counts/types.

The current calendar grid starts weeks on Sunday. Preserve that convention unless the audit finds an established product-wide alternative.

### 4.5 Scrollable agenda

Place the agenda directly below the month grid. The agenda should:

- Have a defined maximum height so the entire page does not grow indefinitely when a month has many events.
- Scroll internally; the month grid and its month navigation should remain visible while the user scrolls the agenda.
- Use a responsive height. On narrow/mobile layouts, avoid a tiny nested scroll region; consider a viewport-relative maximum or a natural expansion that remains usable.
- Group entries by date, with each date displayed once.
- Sort events within the same day by start time, with a deterministic tie-breaker.
- Show a compact event row with the event type, title, start/end time (or “All day”), location/venue, and relevant status/relationship tags where useful.
- Make each row an accessible link to the existing detail route.
- Use the current event detail routes: `/tournaments/:slug` and `/training/:id`.
- Have distinct loading, error, empty-month and empty-selected-date states.

Suggested status copy:

- No date selected: `Showing all events for December 2026 · 8 events`.
- Date selected: `Showing 2 events for Saturday, 12 December · View all`.
- No results for a date: `No events scheduled for this date · View all`.
- No events in the month: `No tournaments or training sessions scheduled this month.`

The exact wording can be adjusted to match the product's tone.

### 4.6 Multi-day tournaments

Multi-day tournaments need special attention:

- Mark every tournament-local date occupied by the tournament in the compact grid.
- Do not render a separate agenda row for the same tournament on every day.
- In the month agenda, show the tournament once, grouped under its start date if that start date is inside the displayed month.
- If it started before the displayed month but overlaps the month, show it once at the beginning of the visible month with an `Ongoing` or date-range indication. Do not omit it merely because its start date is outside the month.
- If the user selects any date covered by the tournament, include the tournament in that date's filtered agenda.
- Preserve all-day and timezone semantics from the API.

If these rules conflict with how the current API represents event end times (especially exclusive versus inclusive ends), inspect and test the existing contract rather than guessing.

## 5. Event types and filters

### 5.1 Combined event scope

The calendar component must be able to display:

- Tournaments only.
- Training only.
- Both tournaments and training sessions.

A compact event-type filter (for example `All events`, `Tournaments`, `Training`) is recommended where appropriate. Default to **All events** on the four calendar surfaces unless a strong existing page convention makes a different default more intuitive.

The event-type filter controls both grid indicators and agenda rows. It must not change or erase other filters.

### 5.2 Keep filters scoped to their resource

Do not pass tournament-only filters to training API calls or training-only filters to tournament API calls.

- On `/tournaments`, the existing tournament filters continue to apply to tournament results. If training is visible, add only the relevant training filters needed for that page; avoid duplicating the full Training filter form unnecessarily.
- On `/training?view=calendar`, existing status, mine, training-series and organisation filters continue to apply to training results. Tournament filters remain separate and minimal.
- On `/`, preserve `showMyTournaments`, `showMyTraining` and the 25 km radius filter. Ensure the selected filters apply consistently to the grid markers and agenda.
- On `/schedule`, make `My schedule only` apply to both event types using the existing participation semantics, if the current API contracts confirm it. For tournaments, use participation (`mine`) rather than following; for training, use the existing `mine` parameter. Guests should not be shown a misleading personal filter if it cannot work for them.

The UI should make it clear whether users are seeing all public events or only events they participate in.

### 5.3 Loading and pagination

- Keep existing page-specific fetch functions where possible.
- Tournament results must be fully paginated for the requested interval, not capped at the first page without a visible warning.
- Use abort/cancellation or stale-request protection when the month, filters or route changes quickly.
- Do not clear already-loaded content unnecessarily while refreshing if the current design supports a stable loading state.
- Avoid duplicate requests when state changes do not materially change the query.
- Handle partial failures deliberately. If one resource loads and the other fails, decide whether the calendar can still show the successful resource with a warning. Do not silently present incomplete data as a complete result.

## 6. Suggested frontend architecture

The aim is to share the **calendar presentation and event-date logic** while allowing each route to preserve its own domain filters and page purpose.

### 6.1 Suggested component composition

Possible structure (adapt to existing naming and component organisation):

```text
src/components/calendar/
  MonthAgendaCalendar.tsx       # Composition: month grid + scrollable agenda
  CompactMonthGrid.tsx          # Date cells, selection and small event markers
  EventAgendaList.tsx            # Date groups and scrollable event rows
  CalendarEventRow.tsx           # Compact row for a training or tournament
  CalendarToolbar.tsx            # Reuse/extend existing month navigation
```

The component name and exact file split are suggestions. Avoid creating multiple very small components if that makes the implementation harder to follow.

A good end state is one shared calendar experience, not four copies with slightly different markup.

### 6.2 Normalised event representation

Consider a frontend-only normalised event type so the grid and agenda do not need to understand the full API shape of both models.

Illustrative shape only:

```ts
type CalendarEventType = "training" | "tournament";

interface CalendarEventItem {
  id: string;                    // e.g. `training:123`, `tournament:abc`
  type: CalendarEventType;
  title: string;
  startsAt: string;
  endsAt: string;
  timeZone?: string | null;
  allDay?: boolean;
  locationLabel?: string | null;
  href: string;
  status?: string | null;
  badges?: string[];
  // Keep a source reference or typed payload only if needed by navigation/rendering.
}
```

Do not duplicate API-owned fields unnecessarily. It may be better to use discriminated unions that retain the original `TrainingSession` or `Tournament` object, especially if status, timezone or display details are needed by existing helpers.

Create adapters from the existing API types to the calendar representation. Keep event identity stable and type-prefixed so a training ID and tournament ID cannot collide.

### 6.3 Date and grouping utilities

Consider extracting pure functions for:

- Converting an event to its calendar-local date or date keys.
- Determining all month-grid dates occupied by an event.
- Determining whether an event overlaps a selected day.
- Determining whether an event overlaps the displayed month.
- Grouping month agenda rows by a single display date.
- Sorting items deterministically.
- Returning counts/types for calendar markers.

Reuse `monthGridDays`, `toISODate`, `tournamentDayKeys`, `tournamentsByDay` and other existing utilities where they fit. Do not reimplement timezone/date rules in each page.

Important distinction: the **calendar marker map** may contain a multi-day tournament on several date cells, while the **agenda list** should show that tournament only once.

Keep date utilities pure and test them independently of React components.

### 6.4 Data loading architecture

Prefer route/page-level data loading with shared presentation components:

- Each route remains responsible for the filters and query parameters that belong to its page.
- Each route passes the already-loaded tournaments and training sessions (or normalised events) into the shared calendar.
- If request-building and combined loading logic become genuinely duplicated, extract a narrowly scoped helper or hook. Avoid an over-general hook with many unrelated options merely to force all pages into one API abstraction.
- Keep tournament pagination in the established `fetchAllTournamentPages` helper or its current equivalent.
- Preserve cancellation and stale-response protection.

If a shared hook is introduced, make its inputs explicit (month range, resource filters, optional `AbortSignal`) and ensure the output reports loading/error state per resource or otherwise communicates partial failures accurately.

### 6.5 Existing components to evaluate before creating replacements

- `CalendarGrid.tsx`: currently lays full event content into each day. It may remain for other views or be refactored, but the proposed compact grid needs marker-oriented cells.
- `CalendarEvent.tsx`: may be reusable for an agenda row with a compact variant, or may be better left as the existing grid event surface.
- `CalendarToolbar.tsx`: reuse its navigation controls and accessibility approach. Extend only as required for month-only navigation and compact layouts.
- `UpcomingAgenda.tsx`: likely the best starting point for combined-event rendering and Home integration. Consider extracting its event adapters and date logic.
- `TrainingCalendarGrid.tsx`: evaluate whether it can be retired from the default calendar mode or retained for a true week view.
- `tournamentsByDay(...)` and `tournamentDayKeys(...)`: reuse for multi-day tournament handling.

Do not leave obsolete calendar implementations in active use just because a replacement has been added. Remove dead code only after checking all imports and routes.

## 7. Route-by-route implementation requirements

### 7.1 Home — `/`

Goal: a dashboard-sized combined events calendar that does not compete with the weather/location content.

Requirements:

- Change the Home agenda's default from week to month, unless usability testing reveals a strong reason not to.
- Use the compact month grid plus scrollable agenda.
- Show both tournaments and training sessions.
- Preserve location search/detection, the existing 25 km filter, `showMyTournaments` and `showMyTraining`.
- Keep event rows compact; show useful location/time details but avoid turning this into a large directory.
- Preserve the existing links to `/training?view=calendar` and `/tournaments`, but make their labels/placement consistent with the new combined display.
- Make month navigation and selected-date behaviour independent from weather/location state.
- The 25 km filter should affect both event types only if the current API supports the relevant radius parameters for each. Verify actual API semantics; do not imply that a location filter applies to a resource if its query was not filtered.

### 7.2 Tournaments — `/tournaments`

Goal: keep the tournament directory identity while making its calendar a combined community event calendar.

Requirements:

- In `view=calendar`, render tournaments and training sessions in the shared compact calendar.
- Keep current tournament filters and organisation options. They must continue to affect tournament results as they do today.
- Add the minimum training-specific filtering needed to make the additional event type useful; avoid a second large filter panel by default.
- Add/retain a clear event-type selector. The proposed default is `All events` in calendar mode.
- Selecting a tournament row opens `/tournaments/:slug`; selecting training opens `/training/:id`.
- Keep the existing tournament-only list mode unless the agent identifies a strong reason to make the list combined too. Do not silently change what `view=list` means.
- Preserve existing URL parameters (`view`, `range`, `cursor`, `month`, filters, relationship) and tests. Add selected-date URL state only if it can be introduced without breaking the existing contract.

### 7.3 Training — `/training?view=calendar`

Goal: retain the training directory, but make its calendar mode useful as a combined schedule.

Requirements:

- In `view=calendar`, render training sessions and tournaments together using the shared calendar.
- Keep status, mine, training-series and organisation filters scoped to training sessions.
- Add a simple tournament visibility control or rely on the common event-type selector; do not apply training-series or status filters to tournaments.
- Selecting a training row opens `/training/:id`; selecting a tournament row opens `/tournaments/:slug`.
- Keep the training list mode training-specific unless intentionally redesigned.
- Preserve the existing `view=list|calendar`, `range`, `cursor`, `status`, `mine`, `training_series_id` and `organisation` URL behaviour. If the compact calendar makes week mode unnecessary, handle old `range=week` links gracefully and document the final decision.
- Ensure cancelled/private training sessions keep their existing status and visibility rules.

### 7.4 Schedule — `/schedule`

Goal: the main combined schedule, showing both types of upcoming events in one month/agenda experience.

Requirements:

- Replace or evolve the current training-only list into the shared compact month grid plus scrollable combined agenda.
- Show tournaments and training sessions together by default, subject to the intended public/private visibility rules.
- Preserve the `My schedule only` concept.
- For a signed-in player, use the existing API semantics so the personal view includes training sessions they participate in and tournaments they participate in. For tournaments, use the existing `mine` participation filter; do not include followed tournaments unless the product explicitly defines that as part of the personal schedule.
- For guests, hide or disable the personal-only control if the API cannot apply it meaningfully. Confirm route accessibility and user experience before changing this behaviour.
- Preserve cancelled training indicators and existing private-session visibility protections.
- Use the same event detail routes as the other pages.
- Consider adding the same event-type selector, but avoid unnecessary controls if the Schedule page is intended to be an all-events view.

## 8. URL state and navigation

The existing pages have different URL contracts. The implementation must not flatten these into one new contract without a migration plan.

Suggested principles:

- Keep existing month/cursor navigation parameters working.
- A selected date may be held in component state or represented by an optional `date=YYYY-MM-DD` parameter. Choose the simplest approach that supports expected navigation/back behaviour.
- If selected date is URL-backed, validate it, ensure it belongs to the displayed month (or deliberately navigate to its month), and clear it on month navigation.
- Preserve existing query parameters when updating one field. Do not accidentally discard filters when the month or selected date changes.
- Switching between list and calendar should preserve relevant filters and the displayed month.
- Links from Home should open the calendar route with the correct default view and, where appropriate, the current month.

## 9. Accessibility, responsive behaviour and visual style

- Continue the existing restrained black/white visual language. Do not introduce gradients, beach illustrations or a different design system as part of this task.
- Ensure event type is indicated with more than colour alone.
- Make date cells keyboard accessible buttons (or an equivalent semantic control) with clear focus indicators.
- Use `aria-pressed`, `aria-current="date"`, accessible labels or equivalent semantics appropriately.
- Ensure agenda links have descriptive accessible names.
- Use semantic headings for month, selected date and date groups.
- Support keyboard navigation where consistent with existing controls; at minimum every date and event must be reachable and actionable without a mouse.
- Check narrow mobile widths, desktop, tablet, high zoom and reduced motion settings.
- Do not rely on hover to reveal event information.
- Ensure the inner agenda scroll region is not too short on mobile and does not trap keyboard/touch scrolling.
- Keep text, markers and hit targets legible at the smallest supported layout.

## 10. Suggested implementation phases

The sequence below is a recommendation. The coding agent may combine or reorder phases if repository inspection shows a better path, but should keep changes reviewable and testable.

### Phase 0 — Audit and baseline

**Objective:** confirm the current implementation before changing it.

Tasks:

1. Inspect the four routes in the running local app and identify their current visual layout and responsive behaviour.
2. Inspect current frontend source, styles, tests and route definitions. Do not rely solely on the file list in this plan.
3. Inspect API request/response contracts for training sessions and tournaments, including range overlap, pagination, `mine`, event timezone and private/cancelled visibility.
4. Identify all imports/usages of `UpcomingAgenda`, `CalendarGrid`, `TrainingCalendarGrid`, `CalendarToolbar` and related helpers.
5. Record the current query-string behaviour, especially for `/tournaments` and `/training?view=calendar`.
6. Run existing frontend lint, typecheck/build and relevant tests before editing. Record any pre-existing failures separately.

**Deliverable:** a short audit summary with confirmed file paths, reusable logic, known risks and any suggested changes to this plan.

**AI prompt:**

> Audit the BeachVolleyballHub frontend and API for the requested unified tournament-and-training calendar. Inspect `/`, `/tournaments`, `/training?view=calendar` and `/schedule` in source and, where possible, the running local app. Trace data fetching, URL state, filters, date/timezone handling, pagination, visibility and tests. Identify existing components/utilities that should be reused or consolidated. Do not change code yet. Compare the current implementation with this plan, identify inconsistencies or duplicated logic, and recommend a concrete implementation approach. Treat this plan as guidance rather than a fixed specification. Include current baseline test/build results and any API gaps.

### Phase 1 — Define the shared event/date model

**Objective:** implement and test event normalisation and calendar date logic before the visual rollout.

Tasks:

1. Define the smallest useful discriminated union or normalised event type for tournaments and training sessions.
2. Add adapters from the existing API types.
3. Reuse existing timezone-aware tournament date helpers.
4. Implement pure helpers for calendar markers, event overlap with a selected day/month, and one-time agenda grouping.
5. Ensure multi-day tournaments mark all covered dates but appear once in the agenda.
6. Add tests for timezone boundaries, all-day events, multi-day events, events crossing a month boundary, selected-day matching, deterministic ordering and empty days.

**AI prompt:**

> Implement the shared calendar event/date layer after auditing the actual types and existing utilities. Reuse `src/utils/calendar.ts`, `src/utils/tournaments.ts` and training helpers where appropriate. Do not create a competing timezone system. The month grid must mark all dates occupied by a multi-day tournament, but the agenda must show that tournament only once. A selected date must match any day covered by that tournament. Include tests for boundary cases and explain any changed assumptions. Do not add backend fields or dependencies unless the current API contract requires them.

### Phase 2 — Build the compact month + agenda component

**Objective:** create the shared visual component in isolation.

Tasks:

1. Implement the compact monthly grid with date numbers and restrained event indicators.
2. Implement date selection and clear-selection behaviour.
3. Implement the agenda grouped by day with a maximum height and internal scrolling.
4. Implement month navigation and Today behaviour.
5. Add empty/loading/error states and partial-resource error handling if appropriate.
6. Make event rows open the correct existing detail route.
7. Add component tests for initial unselected state, selecting a date, selecting it again to clear, View all, month changes, event type filtering and multi-day events.
8. Validate the component at mobile and desktop breakpoints.

**AI prompt:**

> Build the reusable compact calendar experience: a small month grid above a scrollable agenda. On initial render, no individual date is selected and the agenda shows all events in the displayed month. Selecting a date filters the agenda; selecting the same date again or pressing View all restores the whole month. Changing month clears the date selection and shows all events in the new month. Calendar cells show only dates and small type-aware markers, never full event names. The agenda contains compact, accessible event rows grouped by date. Reuse the existing visual language and existing calendar primitives where suitable. Do not build a second independent calendar system. Add focused tests and responsive styling.

### Phase 3 — Integrate Home

**Objective:** convert the existing combined Home agenda to the new shared experience.

Tasks:

1. Set the initial range to the current month.
2. Replace the full event cards inside grid cells with compact indicators.
3. Add the scrollable monthly agenda below.
4. Preserve location, radius and personal-event filters.
5. Ensure filter changes update both markers and agenda.
6. Verify tournament pagination, location radius behaviour and training date filtering.
7. Preserve useful links to the full Tournaments and Training pages.

**AI prompt:**

> Integrate the shared month-plus-agenda component into Home by evolving `UpcomingAgenda` rather than adding a second Home calendar. Default to the current month with no selected date. Display tournaments and training together. Preserve the existing location search/detection, 25 km filter, `showMyTournaments` and `showMyTraining` behaviour. Check that each filter affects both the calendar indicators and agenda. Preserve pagination and cancellation behaviour. Keep the Home component compact so it remains a dashboard section rather than a full directory. Add/update Home integration tests.

### Phase 4 — Integrate Tournaments

**Objective:** add training events to the Tournaments calendar without weakening the tournament directory.

Tasks:

1. In calendar mode, load training sessions for the same displayed month/range as tournament records.
2. Combine both event types through the shared normaliser/component.
3. Keep tournament filters scoped to tournaments and add only necessary training controls.
4. Ensure default calendar scope is clear and includes both event types.
5. Keep the tournament list mode and tournament detail navigation intact unless the audit supports a deliberate extension.
6. Preserve URL state and old bookmarked links.
7. Test mixed events, tournament-only and training-only scopes, date selection, month navigation, filters and pagination.

**AI prompt:**

> Update `/tournaments` so its calendar mode uses the shared compact month grid and scrollable agenda and can display both tournaments and training sessions. Do not turn tournament-specific filters into training filters. Preserve the tournament directory's list mode, existing tournament query parameters, relationship semantics, organisation filters and detail navigation. Fetch all tournament pages and load training sessions for the same period. Add a clear event-type filter with All events as the proposed default. Confirm URL compatibility and test both event types and existing tournament functionality.

### Phase 5 — Integrate Training

**Objective:** add tournament events to the Training calendar while preserving training management behaviour.

Tasks:

1. In `view=calendar`, load tournaments for the displayed month in addition to existing training sessions.
2. Use the shared component.
3. Keep status, mine, series and organisation filters scoped to training sessions.
4. Provide clear event-type filtering.
5. Keep training list mode, session detail navigation, create-session controls, templates and series actions intact.
6. Review `range=week` compatibility and make an explicit decision rather than silently breaking it.
7. Test both event types and all existing training filters.

**AI prompt:**

> Update `/training?view=calendar` to use the shared compact month-plus-agenda component and include tournaments as well as training sessions. Preserve training filters, training list mode, templates/series actions, create-session permissions, status rendering and current URL contract. Tournament results must use the correct time range and all result pages. Do not apply training status/series/organisation filters to tournaments. Keep the default calendar state unselected so all month events appear. Test the existing training workflows as well as the new combined calendar.

### Phase 6 — Integrate Schedule

**Objective:** make `/schedule` the combined schedule for both event types.

Tasks:

1. Add tournament loading alongside existing training-session loading.
2. Replace/evolve the training-only list into the shared compact month plus agenda.
3. Preserve the `My schedule only` filter and apply it to both APIs using participation semantics.
4. Confirm guest behaviour and private-session/tournament visibility.
5. Preserve cancelled training indicators and relevant status labels.
6. Keep detail navigation consistent.
7. Test personal and all-events views, including accounts with no participating events.

**AI prompt:**

> Convert `/schedule` into the combined tournament-and-training calendar using the shared month-plus-agenda component. Preserve the intent of `My schedule only`: training sessions the current player participates in and tournaments the account participates in, using the existing `mine` API semantics. Do not include followed tournaments unless product behaviour explicitly requires that. Confirm guest access, private event visibility and cancellation handling. Avoid adding a new API endpoint or model if existing endpoints are sufficient. Add integration tests for all-events and personal-schedule states.

### Phase 7 — Cross-route QA and cleanup

**Objective:** ensure all four calendar surfaces behave consistently and the implementation is maintainable.

Tasks:

1. Compare the four routes side by side for consistent month navigation, markers, selected date, agenda grouping, row details and scrolling.
2. Test all four routes at mobile, tablet and desktop sizes.
3. Test month changes, current day, month boundaries, DST/timezone edge cases and multi-day tournaments.
4. Test empty states, one-resource failure, both-resource failure, slow requests and rapid filter/month changes.
5. Test signed-in and guest states and resource privacy/visibility.
6. Verify existing query parameters and bookmarked URLs.
7. Run relevant unit, component and integration tests, lint, TypeScript build and production build.
8. Remove unused components/helpers only after confirming there are no remaining usages.
9. Update any relevant developer documentation.

**AI prompt:**

> Perform a full cross-route review of the unified calendar on `/`, `/tournaments`, `/training?view=calendar` and `/schedule`. Verify visual consistency, responsive layout, accessibility, event-type filtering, date selection, internal agenda scrolling, multi-day/timezone behaviour, pagination, loading/error states, private visibility and URL compatibility. Run lint, typecheck/build and relevant tests. Fix regressions caused by this work, but distinguish pre-existing failures. Remove only genuinely unused code. Report changed files, test results, any deviations from this plan and any remaining limitations.

## 11. Test matrix and acceptance criteria

The change is ready when the following behaviours are verified.

### Core calendar behaviour

- [ ] The calendar opens on the current month (or a valid month already encoded in the URL).
- [ ] No individual date is selected initially.
- [ ] With no date selected, the agenda shows all matching tournaments and training sessions for the displayed month.
- [ ] The agenda is grouped by date and sorted chronologically.
- [ ] The agenda has a bounded, usable scroll area and the calendar remains visible while it is scrolled.
- [ ] Selecting a date filters the agenda to that date.
- [ ] Selecting the same date again clears the selection.
- [ ] View all clears the date selection and restores the month agenda.
- [ ] Changing month clears the selected date and loads the new month's events.
- [ ] Today returns to the current month without automatically selecting today's date.
- [ ] Event-type controls update both date markers and agenda rows.

### Event correctness

- [ ] Training sessions and tournaments are visually distinguishable without colour alone.
- [ ] Each event opens its correct detail route.
- [ ] Tournament dates respect the tournament's declared timezone.
- [ ] Multi-day tournaments mark every occupied date.
- [ ] Multi-day tournaments appear once in the month agenda, not once per day.
- [ ] A tournament overlapping the selected month is not omitted merely because it began in the previous month.
- [ ] Selecting any date covered by a multi-day tournament includes it in the agenda.
- [ ] All-day, cancelled, private and other relevant status treatments are preserved.
- [ ] Tournament pagination is complete; no silent first-page-only calendar.

### Route-specific behaviour

- [ ] Home retains location search/detection, 25 km radius and personal-event filters.
- [ ] Tournaments retains its filter form, organisation options, relationship semantics and tournament-only list mode.
- [ ] Training retains its status, mine, series and organisation filters, training-only list mode, templates, series and create permissions.
- [ ] Schedule includes both event types and its personal schedule filter applies to participation in both resource types.
- [ ] Existing links and query-string contracts continue to work, or documented migrations are provided.

### Quality

- [ ] No new database migration or API endpoint is added unless a demonstrated gap requires it.
- [ ] Loading, empty, selected-date-empty, error and partial-error states are clear.
- [ ] Rapid navigation/filter changes do not show stale results.
- [ ] Keyboard and screen-reader users can navigate dates and event rows.
- [ ] The compact grid and agenda work on mobile, tablet and desktop.
- [ ] Lint, TypeScript checks, relevant tests and production build pass, with pre-existing failures separately identified.

## 12. Risks and decisions to watch

1. **Mixed page meaning:** `/tournaments` and `/training` are domain directories, not necessarily general calendars. The recommended compromise is to combine events in calendar mode but preserve their domain-specific list views and filters.
2. **Filter complexity:** avoid duplicating two large filter panels. Use a simple event-type selector and retain existing resource-specific filters.
3. **Tournament timezone:** the month marker and selected-day filter must use tournament-local dates. Do not use the browser timezone for tournament-day matching.
4. **Multi-day overlap:** a tournament that started before the current month must still be discoverable during its active dates.
5. **Pagination:** tournament APIs return paginated results. A month view must retrieve all required pages or visibly disclose a limit.
6. **Personal schedule semantics:** use participant relationships, not follows, for `My schedule only`, unless the product intentionally broadens the meaning.
7. **Scroll usability:** a fixed-height agenda is useful on desktop but can become frustrating on mobile. Validate the height and touch/keyboard scroll behaviour.
8. **URL compatibility:** `Tournaments` and `Training` have existing URL state. Selected-date state and any decision to simplify week mode must not break existing bookmarks.
9. **Partial failures:** a failure loading tournaments should not silently make a combined calendar look like there are no tournaments; communicate incomplete results.
10. **Visual consistency:** use existing tokens/styles and the established BeachVolleyballHub visual language. This task is not the broader visual identity redesign.

## 13. Final implementation report expected from the AI agent

At completion, ask the agent to provide:

- A summary of the final shared calendar architecture.
- A route-by-route description of what changed.
- Files created, changed and removed.
- Any API or backend changes and why they were unavoidable (ideally none).
- How tournament timezone and multi-day events are handled.
- How filters and personal-schedule semantics work on each page.
- How URL state/backward compatibility was preserved.
- Test, lint, typecheck and build results.
- Any deviations from this plan and the reasons for them.
- Any remaining known limitations or follow-up work.


## 14. Verification audit baseline (9 December 2026)

Phase 0 ([`phases/phase-00-audit-and-baseline.md`](./phases/phase-00-audit-and-baseline.md)) verified this plan against the current code before implementation. Summary:

### 14.1 Files referenced in §3 — all confirmed present

`src/pages/Home.tsx`, `src/components/home/UpcomingAgenda.tsx`, `src/components/calendar/CalendarGrid.tsx`, `CalendarEvent.tsx`, `CalendarToolbar.tsx`, `src/utils/calendar.ts`, `src/utils/tournaments.ts`, `src/pages/Tournaments.tsx`, `src/hooks/useTournaments.ts`, `src/components/TournamentFilterForm.tsx`, `src/pages/Training.tsx`, `src/components/training/TrainingCalendarGrid.tsx`, `src/components/training/TrainingFilterForm.tsx`, `src/utils/training.ts`, `src/pages/Schedule.tsx` — all exist in `beachvolleyballhub/src`.

### 14.2 §3 behaviour findings — all confirmed consistent

- Home requests training + tournaments together; defaults to week view; supports the personal and radius filters described.
- `CalendarGrid` renders full event cards inside date cells (more than the compact target).
- `UpcomingAgenda` groups tournaments by start date only and does not use the multi-day `tournamentsByDay` logic for marking every date.
- Tournaments: calendar/list URL-backed, calendar default; tournament-only calendar; timezone-aware multi-day helpers; `useTournaments("all", rangeFilters)`.
- Training: `view=list|calendar`; training-only calendar via `TrainingCalendarGrid`; grouped-week list mode.
- Schedule: training-only chronological list; `My schedule only` → `mine`; no calendar grid, tournament query or shared toolbar.
- API: tournament queries use half-open overlap `[starts_at, ends_at)` (`TournamentQuery`); training sessions use start-date-only `starts_at_from`/`starts_at_to`; tournament index paginated (`per_page` ≤ 100) with `mine` = participating.

**No contradictions between this plan and the code were found.** The gaps below are the planned work itself, not plan errors.

### 14.3 Gaps to implement (plan → phase mapping)

| # | Gap | Phase |
|---|-----|-------|
| 1 | Home defaults to week view; target month default | Phase 3 |
| 2 | `CalendarGrid` renders full event cards in cells; target compact markers | Phase 2 |
| 3 | `UpcomingAgenda` not multi-day-aware for tournament markers | Phase 1 |
| 4 | No shared normalised event type / adapters | Phase 1 |
| 5 | No shared `MonthAgendaCalendar` / `CompactMonthGrid` / `EventAgendaList` / `CalendarEventRow` | Phase 2 |
| 6 | `/tournaments` calendar does not load training sessions | Phase 4 |
| 7 | `/training?view=calendar` does not load tournaments | Phase 5 |
| 8 | `/schedule` lacks calendar grid, tournament query, shared toolbar | Phase 6 |
| 9 | `src/pages/Tournaments.tsx.bak` stale backup | Phase 7 |

### 14.4 Pre-implementation baseline (beachvolleyballhub, main branch)

| Command | Result |
|---------|--------|
| `npm run test` (Vitest) | 34 failed / 1336 passed (9 failed files) — pre-existing, unrelated to calendar work (matches IDENTITY-277's recorded failures) |
| `npm run lint` (ESLint) | 55 problems (39 errors, 16 warnings) — pre-existing |
| `npx tsc --noEmit` | Passes clean |

Phase 7 must distinguish regressions caused by this work from these pre-existing failures.
**The most important outcome is one consistent, compact month calendar with a scrollable agenda showing both tournaments and training sessions, reused across the four routes while preserving each page's existing purpose.**
