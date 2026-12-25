# BeachVolleyballHub --- Weekly Playing Availability Timetable

## Product definition, implementation plan, AI-agent prompts, and documentation requirements

**Status:** Proposed implementation plan\
**Product:** BeachVolleyballHub (BVBH)\
**Repositories:** - Frontend:
https://github.com/romalopes/beachvolleyballhub_frontend - API:
https://github.com/romalopes/beachvolleyballhub_api

------------------------------------------------------------------------

## 1. Objective

Build a shared **Weekly Playing Availability Timetable** that allows
members of a BeachVolleyballHub Group to indicate when they are
available to play beach volleyball.

The experience should resemble a shared weekly calendar or timetable,
rather than a conventional event booking form or a simple poll
containing a manually entered list of dates.

A member should be able to open a group's timetable, navigate to a
particular week, and select the hours or time slots during which they
are available. Other members can do the same. The timetable then
aggregates the responses and makes it easy to see:

-   How many players are available during each time slot.
-   Which players are available during a selected time slot.
-   Which days and times are likely to work for the group.

Availability is an indication of possibility, not a confirmed commitment
to attend a game. Once members identify a suitable time, they can
coordinate the actual game separately.

The feature should support informal playing communities, not just
coach-managed groups.

## 2. Product principles and scope

### 2.1 Core principles

1.  **The weekly timetable is the primary interface.** Do not implement
    the feature as only a list of poll options.
2.  **Availability is date-specific in the first release.** A member
    marks availability for a particular date and time.
3.  **Members can select multiple time slots.**
4.  **Availability is collaborative.** Members see aggregated
    availability from the other eligible members.
5.  **Availability is not a booking or commitment.** Do not imply that a
    game is confirmed merely because several players are available.
6.  **Groups are playing communities.** A Group is a general-purpose
    community of players and must not be treated only as a coach's
    player-selection tool.
7.  **Keep the first release focused.** Do not add equipment management,
    court-model changes, recurring schedules, payments, or a full
    event-booking lifecycle.
8.  **Follow existing BVBH architecture and conventions.** Inspect the
    actual repositories before deciding implementation details.

### 2.2 In scope for the first release

-   A Playing Schedule associated with an eligible owner (at minimum, a
    Group).
-   Weekly calendar/timetable view.
-   Week navigation.
-   Date and time-slot availability.
-   Members selecting and unselecting multiple slots.
-   Aggregated availability counts.
-   Display of the players available in a selected slot.
-   Schedule creation, editing, closing, and reopening, subject to
    permissions.
-   Clear distinction between available and unavailable/not selected.
-   Responsive desktop and mobile layouts.
-   Appropriate API authorization and validation.
-   Tests, documentation, and migration/deployment instructions.

### 2.3 Explicitly out of scope for the first release

Do not implement these unless repository investigation identifies an
existing dependency that makes a small change unavoidable. If so,
explain it and request approval before expanding scope.

-   Equipment inventory or equipment availability (balls, nets, lines,
    etc.).
-   Changes or extensions to the existing `Court` model.
-   Court booking or reservation.
-   Confirmed game/event creation and attendance management.
-   Recurring weekly availability rules.
-   Paid events, payments, or subscriptions specific to this feature.
-   Image or video attachments.
-   Group chat or direct messaging.
-   Automatic calendar invitations or external calendar synchronisation.
-   Complex notification campaigns.
-   Coach-only scheduling assumptions.

The feature may later link to an event or game, but that is not part of
this implementation.

------------------------------------------------------------------------

## 3. User experience

### 3.1 Entry point

Provide a clear entry point from the relevant Group page. The precise
placement should follow the current BVBH navigation and design system.

Potential label: **Playing Availability** or **Playing Timetable**.

Do not introduce a separate top-level navigation item unless the
existing information architecture makes that necessary.

### 3.2 Schedule creation

An authorised group member should be able to create a schedule with:

-   Title (required).
-   Optional description or instructions.
-   Start date / selected week, or an initial week range as supported by
    the design.
-   Time-slot configuration (for example, hourly slots or a configurable
    interval).
-   Optional opening and closing dates if consistent with existing
    application patterns.

The schedule should present a weekly calendar. The creator should not
need to manually create every date/time combination as a separate poll
option.

The agent must inspect existing date/time and calendar conventions
before choosing the data model and UI interaction.

### 3.3 Weekly timetable

The main view should display:

-   Days of the week as columns.
-   Times as rows.
-   Date labels for each day.
-   Availability information within each time cell.
-   A clear indication of the current selected week.
-   Previous-week and next-week navigation.
-   A way to return to the current week.
-   A clear indication of the schedule's open/closed state.

The time range should be practical and configurable where appropriate.
Avoid rendering an unnecessarily large 24-hour grid if the product's
existing conventions support a sensible daily range.

The design must work on narrow screens. The agent should investigate the
existing calendar components and decide whether to reuse or extend them.
On mobile, a horizontally scrollable timetable, day-by-day layout, or
another accessible responsive presentation may be appropriate. Document
the decision and rationale.

### 3.4 Selecting availability

A member should be able to:

1.  Select a date/time cell to mark themselves available.
2.  Select multiple cells.
3.  Select a continuous range if this can be implemented cleanly and
    accessibly.
4.  Remove their availability from a previously selected cell.
5.  Review their own selections clearly.
6.  Save changes with clear success and error feedback.

The interaction should avoid accidental selection when the user is
navigating or scrolling the calendar.

Do not interpret an unselected cell as a firm declaration that the
player is unavailable. It means only that the player has not marked
themselves available.

### 3.5 Aggregated availability

For each time slot, show the number of members who marked themselves
available.

When a user selects or opens a slot, show the names of the available
members, subject to the Group's existing visibility and membership
rules.

Consider a simple visual scale for availability density, but ensure that
colour is not the only way to communicate counts or state.

Do not invent a minimum player threshold as a hard-coded business rule.
If a threshold is useful, make it an optional display/configuration
decision and document it.

### 3.6 Availability status language

Use wording that does not imply a commitment:

-   "Available" means the member may be able to play.
-   "Not marked" means no availability response has been recorded for
    that slot.
-   "Players available" is an aggregate count.
-   Avoid labels such as "Confirmed", "Booked", or "Game scheduled" in
    this feature.

### 3.7 Schedule lifecycle

At minimum, support:

-   Open: members can add or remove availability.
-   Closed: members can view results but cannot change availability.

The creator and permitted administrators should be able to close and, if
appropriate, reopen a schedule.

The agent must inspect existing status conventions and permissions
before finalising lifecycle rules.

------------------------------------------------------------------------

## 4. Domain and ownership decisions

### 4.1 Existing Group concept

The Group domain should represent a general-purpose community of
players. It can be:

-   An independent playing group.
-   A group associated with an Organisation.
-   A social or informal community.
-   A group used for organised activities.

Review and update outdated documentation, model comments, and code
comments that describe Groups exclusively as coach-managed selection
aids.

Do not change unrelated Group behaviour or membership rules as part of
this feature.

### 4.2 Schedule ownership

The initial product direction is Group-first. However, the architecture
should be evaluated for possible Organisation-level schedules.

Investigate these alternatives:

**Option A --- Group-only ownership** - A schedule belongs to one
Group. - Members eligible to respond are active members of that Group. -
Simpler first release and strongest fit for informal playing
communities.

**Option B --- Group or Organisation ownership** - A schedule belongs to
either a Group or an Organisation. - A Group schedule is available to
eligible Group members. - An Organisation schedule is available to
eligible Organisation members, subject to agreed permissions. - Requires
clear ownership and participant eligibility rules.

**Option C --- Organisation-only ownership** - Not preferred unless
repository/domain evidence demonstrates that Groups cannot appropriately
own this feature.

Before implementation, recommend one option with reasoning. Do not
silently introduce a polymorphic association. If supporting both Group
and Organisation ownership, assess explicit foreign keys with a database
constraint requiring exactly one owner, versus the project's established
association patterns.

The product owner must approve the Organisation-level scope before it is
implemented.

### 4.3 Decisions requiring confirmation

The agent must identify these as explicit product decisions in its
discovery report rather than inventing answers:

1.  Is the first release Group-only, or should Organisation-level
    schedules also be included?
2.  If Organisation schedules are included, who can respond?
    -   All active Organisation members.
    -   Members of selected Groups only.
    -   Another clearly defined participant set.
3.  If Organisation schedules are included, who can create them?
    -   Any active Organisation member.
    -   Organisation administrators/coaches only.
    -   Another defined permission set.
4.  Should Group schedules be creatable by any active member, or only
    selected roles?

Recommended starting assumption for a Group-owned schedule: any active
Group member can create a schedule and active Group members can respond.
Verify this against current permissions and report any security or
product implications before implementing.

------------------------------------------------------------------------

## 5. Suggested domain model

These names are proposals only. Follow existing naming conventions after
repository inspection.

### 5.1 PlayingSchedule

Represents a timetable created for a Group (and possibly an Organisation
if approved).

Potential attributes:

-   `group_id` (required for Group-first implementation).
-   `organisation_id` (only if Organisation ownership is approved).
-   `created_by_id` or the existing account/profile reference
    convention.
-   `title`.
-   `description`.
-   `status` (`open`, `closed`).
-   `timezone` if required by the existing date/time architecture.
-   Timestamps.

The agent must inspect how the application stores account, profile,
date, and time references. Do not assume a new user/profile
relationship.

### 5.2 PlayingAvailability

Represents one member's availability for one date/time slot.

Potential attributes:

-   `playing_schedule_id`.
-   `player_profile_id` (if consistent with the existing player identity
    model).
-   `starts_at` and `ends_at`, or a date plus start/end time, according
    to the established timezone strategy.
-   Timestamps.

A unique database constraint should prevent duplicate availability
records for the same player and slot.

Consider whether a separate `PlayingScheduleSlot` entity is needed. It
may be useful if the system needs a stable set of shared time slots, but
avoid unnecessary entities if availability can be represented safely and
efficiently as date/time intervals.

### 5.3 Identity and accountless player records

The existing training domain uses `PlayerProfile` in participant
records. Inspect this carefully.

Determine whether availability should be attached to `PlayerProfile`,
Account, or another existing identity model. Preserve support for
accountless player identities if that is a supported part of the current
domain and relevant to group membership.

Do not create a parallel player identity model.

### 5.4 Time and timezone correctness

This is a critical design concern.

-   Inspect how existing events, training sessions, locations, and
    calendars store and display time.
-   Establish whether a schedule is tied to a timezone.
-   Ensure the same slot is displayed consistently to all participants.
-   Handle daylight-saving transitions correctly.
-   Validate that end time is after start time.
-   Avoid ambiguous date-only/time-only conversions.
-   Document the chosen storage and display strategy.

### 5.5 Data integrity

Consider and implement appropriate:

-   Foreign keys.
-   Not-null constraints.
-   Unique indexes.
-   Check constraints.
-   Model validations.
-   Referential deletion behaviour.
-   Authorization checks.

Do not rely solely on frontend validation.

------------------------------------------------------------------------

## 6. API requirements

Inspect existing API routing, controllers, serializers, policies,
service objects, and response conventions before designing endpoints.

The API should support the following capabilities, using the project's
established REST conventions:

1.  List schedules available to the current Group member.
2.  Create a schedule.
3.  Read schedule details and timetable availability for a requested
    week.
4.  Update schedule metadata and lifecycle state.
5.  Retrieve or update the current member's availability for one or more
    slots.
6.  Remove the current member's availability from selected slots.
7.  Retrieve aggregate counts and the eligible members available in a
    selected slot, subject to authorization.

### API design considerations

-   Avoid N+1 queries when retrieving weekly availability and player
    names.
-   Return only the data needed for the requested week.
-   Do not expose availability for users who are not permitted to view
    the Group.
-   Enforce active membership and schedule status on the server.
-   Prevent a user from changing another player's availability unless an
    explicit administrative capability is approved.
-   Use transactions where a bulk availability update could partially
    fail.
-   Make repeated requests safe and predictable.
-   Return validation errors in the established API format.
-   Consider pagination only where it is actually needed.
-   Add appropriate indexes for schedule, date/time, and player lookups.

The final endpoint contract, payload examples, and authorization rules
must be documented before frontend implementation.

------------------------------------------------------------------------

## 7. Frontend requirements

Inspect the existing React/Vite application and identify:

-   Group detail and navigation structure.
-   Existing calendar components and hooks.
-   Existing date/time utilities.
-   API client conventions.
-   State management conventions.
-   Form and validation components.
-   Responsive layout and accessibility patterns.
-   Existing design-system tokens and day/night themes.

Reuse existing components where appropriate. Do not create a parallel
calendar implementation without explaining why reuse is unsuitable.

### Required UI states

-   Loading timetable.
-   Empty schedule / no availability yet.
-   Current user's availability.
-   Other members' availability.
-   Slot selected / slot not selected.
-   Saving / save failed / save succeeded.
-   Schedule closed.
-   No permission / no longer a member.
-   No schedules available.
-   API/network failure.

### Accessibility

-   Keyboard-accessible slot selection.
-   Clear focus states.
-   Accessible names for date/time cells.
-   Screen-reader-friendly availability counts.
-   Do not communicate availability solely through colour.
-   Ensure touch targets are appropriate on mobile.
-   Respect the existing day and night themes.

------------------------------------------------------------------------

## 8. Permissions and security

Create a permission matrix before implementation.

At minimum, evaluate:

  ---------------------------------------------------------------------------
  Action               Schedule   Active Group           Group     Non-member
                        creator         member   administrator 
  -------------- -------------- -------------- --------------- --------------
  View schedule             Yes            Yes             Yes             No

  Create           Per approved   Per approved    Per approved             No
  schedule                 rule           rule            rule 

  Mark own                  Yes            Yes             Yes             No
  availability                                                 

  Remove own                Yes            Yes             Yes             No
  availability                                                 

  Change another  No by default             No         Only if             No
  member's                                          explicitly 
  availability                                        approved 

  Edit schedule    Yes, subject             No      Subject to             No
  metadata             to rules                          rules 

  Close/reopen     Yes, subject             No      Subject to             No
  schedule             to rules                          rules 
  ---------------------------------------------------------------------------

This is a starting matrix, not a substitute for checking current Group
and Organisation permissions. Define how creator permissions behave if
the creator leaves the Group or loses their role.

Security requirements:

-   Authorise every API action.
-   Do not trust IDs or membership claims supplied by the client.
-   Prevent access through guessed schedule IDs.
-   Validate schedule ownership and active membership.
-   Protect against mass assignment.
-   Ensure closed schedules cannot be changed.
-   Ensure a member cannot submit availability for another player.
-   Test cross-Group access explicitly.

------------------------------------------------------------------------

## 9. Performance and scalability

The weekly view should load only the data needed for the requested week.

Investigate:

-   Expected Group sizes.
-   Number of schedules per Group.
-   Number of slots and availability responses per week.
-   Existing query and caching patterns.
-   Whether aggregate counts should be calculated in SQL.
-   Whether a single weekly endpoint is more efficient than multiple
    per-cell requests.

Avoid one API request per calendar cell. Prefer a weekly response
containing the relevant slots, counts, and authorised member
information.

Do not introduce caching or background jobs without evidence that they
are necessary.

------------------------------------------------------------------------

## 10. Testing strategy

### Backend tests

Cover:

-   Schedule creation and validation.
-   Group ownership and membership.
-   Organisation ownership if approved.
-   Active versus inactive membership.
-   Permission matrix.
-   Weekly date boundaries.
-   Timezone and daylight-saving behaviour.
-   Availability creation, update, and removal.
-   Duplicate prevention.
-   Closed schedule behaviour.
-   Cross-Group access denial.
-   Player identity handling.
-   Aggregate counts and member lists.
-   Bulk update transaction behaviour.
-   Query performance / N+1 protection where supported by the project.

### Frontend tests

Cover:

-   Schedule list and detail rendering.
-   Week navigation.
-   Correct date labels.
-   Selecting and unselecting slots.
-   Multiple slot selection.
-   Own availability versus other members' availability.
-   Aggregate counts.
-   Selected-slot member list.
-   Saving, loading, and error states.
-   Closed schedule state.
-   Permission restrictions.
-   Responsive behaviour.
-   Keyboard and accessibility behaviour.
-   Day and night themes.

### Integration and end-to-end tests

Where the repository already has suitable infrastructure, test a
complete flow:

1.  An eligible member creates a schedule.
2.  Another eligible member opens it.
3.  Both select different time slots.
4.  The timetable shows correct aggregate counts.
5.  A member removes availability.
6.  The count updates correctly.
7.  The schedule is closed.
8.  Members can still view results but cannot change availability.
9.  A non-member cannot access or modify the schedule.

Do not introduce a new test framework without first evaluating the
existing one.

------------------------------------------------------------------------

# 11. Implementation phases and AI-agent prompts

The AI agent must complete the phases in order. It must not begin
implementation before completing discovery, presenting the proposed
design, and receiving approval for unresolved product decisions.

Each phase must produce the documentation described below.

## Phase 0 --- Repository and domain discovery

### Objective

Understand the current BVBH implementation and identify the correct
integration points.

### AI prompt

> You are working on BeachVolleyballHub, a Rails API and React/Vite
> frontend.
>
> Investigate the current implementation in both repositories:
>
> -   https://github.com/romalopes/beachvolleyballhub_api
> -   https://github.com/romalopes/beachvolleyballhub_frontend
>
> We want to introduce a Weekly Playing Availability Timetable. Group
> members should be able to navigate a weekly calendar and mark the
> date/time slots when they may be available to play. The timetable
> aggregates availability and displays the number and names of available
> players for each slot. Availability is not a confirmed commitment or a
> booking.
>
> Before proposing code changes, inspect the existing Group,
> GroupMembership, Organisation, OrganisationMembership, Account,
> PlayerProfile, TrainingSession, TrainingSessionParticipant, Location,
> Court, calendar, date/time, authorization, and API patterns.
>
> Groups are intended to be general-purpose player communities,
> including independent and Organisation-associated groups. Identify old
> comments or documentation that incorrectly describe Groups only as
> coach-managed selection aids.
>
> Do not change the Court model. Do not design equipment management. Do
> not implement recurring availability or a confirmed game/event
> lifecycle.
>
> Identify existing frontend calendar components and determine whether
> they can be reused.
>
> Produce a factual discovery report with exact file paths, model
> relationships, routes, components, permissions, test frameworks, and
> relevant existing conventions. Distinguish verified facts from
> assumptions. Identify conflicts or outdated documentation.
>
> Do not modify application code in this phase.

### Required documentation

Create:

`docs/playing_availability/PHASE_0_REPOSITORY_DISCOVERY.md`

Include:

-   Repositories and branches inspected.
-   Relevant models, migrations, associations, and constraints.
-   Relevant controllers, routes, serializers, policies, and services.
-   Existing Group and Organisation membership rules.
-   Player identity model and accountless-player considerations.
-   Existing calendar components and date/time utilities.
-   Existing UI design and responsive conventions.
-   Existing tests and test commands.
-   Relevant files and exact paths.
-   Risks, gaps, assumptions, and unresolved questions.
-   Explicit confirmation that Court and equipment are outside scope.

### Exit criteria

-   Both repositories have been inspected.
-   Existing architecture is described accurately.
-   No code has been changed.
-   Unresolved product decisions are clearly listed.

------------------------------------------------------------------------

## Phase 1 --- Product requirements and UX specification

### Objective

Turn the product concept into a precise, testable specification.

### AI prompt

> Based on the approved discovery report, prepare the detailed product
> requirements and UX specification for the Weekly Playing Availability
> Timetable.
>
> The central interface must be a weekly timetable: days across the
> columns and time slots down the rows. Members can select multiple
> date/time slots for a specific week. The system displays aggregate
> counts and lets authorised members see who is available in a selected
> slot.
>
> The first release uses specific dates and times, not recurring weekly
> availability. A blank cell means no availability has been marked; it
> must not be presented as a definite declaration of unavailability.
> Availability must never be represented as a confirmed game or booking.
>
> Specify desktop and mobile interactions, week navigation, time-slot
> granularity, selection behaviour, saving behaviour, schedule
> lifecycle, empty/loading/error states, and accessibility.
>
> Evaluate whether the schedule should initially belong only to a Group
> or support both Groups and Organisations. Do not assume Organisation
> ownership is approved. Present the alternatives and their
> consequences.
>
> Define the user stories and acceptance criteria. Identify all product
> decisions that require owner approval.
>
> Do not modify application code.

### Required documentation

Create:

`docs/playing_availability/PHASE_1_PRODUCT_REQUIREMENTS_AND_UX.md`

Include:

-   Problem statement and goals.
-   Personas and user stories.
-   Functional and non-functional requirements.
-   Weekly timetable layout and interaction specification.
-   Mobile and desktop behaviour.
-   Time-slot granularity recommendation.
-   Availability language and semantics.
-   Schedule lifecycle.
-   Permissions and visibility requirements.
-   Empty, loading, success, and error states.
-   Accessibility requirements.
-   Out-of-scope items.
-   Acceptance criteria.
-   Open questions and approval decisions.

### Exit criteria

-   The weekly timetable is the primary interaction.
-   Specific-date availability is clearly defined.
-   No ambiguity between availability and commitment remains.
-   Product decisions are recorded for approval.

------------------------------------------------------------------------

## Phase 2 --- Technical architecture and data model

### Objective

Design the backend and frontend integration before coding.

### AI prompt

> Design the technical architecture for the approved Weekly Playing
> Availability Timetable requirements.
>
> Use the existing BVBH architecture and conventions discovered in Phase
> 0. Evaluate the appropriate models, associations, database
> constraints, API endpoints, serializers, authorization policies,
> frontend data flow, and calendar integration.
>
> Explicitly assess whether to use a separate schedule-slot model or
> store availability as date/time intervals. Recommend the simplest
> design that preserves data integrity and supports weekly aggregation.
>
> Follow existing player identity conventions, including PlayerProfile
> if that is the correct domain identity. Do not create a duplicate
> player identity model.
>
> Define timezone storage and display behaviour, including
> daylight-saving transitions.
>
> Avoid polymorphic ownership unless there is a compelling reason
> consistent with the existing architecture. If both Group and
> Organisation ownership are approved, compare explicit foreign keys and
> constraints with established project patterns.
>
> Define API request/response examples and query strategy. Avoid one
> request per calendar cell and prevent N+1 queries.
>
> Include security and permission enforcement. Do not rely on frontend
> checks.
>
> Do not modify application code.

### Required documentation

Create:

`docs/playing_availability/PHASE_2_TECHNICAL_ARCHITECTURE.md`

Include:

-   Architecture overview.
-   Entity relationship diagram (Mermaid).
-   Proposed model attributes and associations.
-   Database constraints and indexes.
-   Ownership and participant eligibility.
-   Timezone strategy.
-   API endpoint specification.
-   Request and response examples.
-   Authorization matrix.
-   Error handling.
-   Query and performance strategy.
-   Frontend component/data architecture.
-   Migration and rollback considerations.
-   Alternatives considered and rationale.

### Exit criteria

-   Data model is internally consistent.
-   API contract is documented.
-   Timezone strategy is explicit.
-   Ownership and permission rules are approved.
-   No implementation has started.

------------------------------------------------------------------------

## Phase 3 --- Detailed implementation plan and task breakdown

### Objective

Create a sequence of small, reviewable implementation tasks.

### AI prompt

> Based on the approved Phase 0--2 documents, prepare a detailed
> implementation plan for both BVBH repositories.
>
> Break work into small tasks with dependencies, exact files expected to
> change, expected code changes, tests, and completion criteria.
>
> Separate database/model work, backend API and authorization, frontend
> timetable, integration, testing, and documentation.
>
> Identify migration ordering and deployment considerations. Include
> rollback instructions.
>
> Do not begin implementation. If a task depends on an unresolved
> product decision, mark it as blocked rather than inventing a decision.
>
> Ensure the plan does not include Court model changes, equipment
> management, recurring availability, or a full game/event booking
> lifecycle.

### Required documentation

Create:

`docs/playing_availability/PHASE_3_IMPLEMENTATION_PLAN.md`

Include:

-   Task IDs and descriptions.
-   Dependencies and execution order.
-   Backend task list.
-   Frontend task list.
-   Database migration plan.
-   Test plan.
-   Documentation tasks.
-   Deployment and rollback.
-   Risks and mitigations.
-   Definition of done for each task.

### Exit criteria

-   Every implementation task has a clear outcome.
-   Dependencies are understood.
-   Both repositories have coordinated task lists.
-   Product owner approval is obtained before implementation.

------------------------------------------------------------------------

## Phase 4 --- Backend implementation

### Objective

Implement the approved backend domain and API.

### AI prompt

> Implement the backend portion of the Weekly Playing Availability
> Timetable according to the approved Phase 0--3 documents.
>
> Before each change, inspect the current code and follow established
> project patterns. Implement database migrations, models, validations,
> associations, indexes, constraints, API endpoints, serializers,
> authorization, and services as required by the approved architecture.
>
> Enforce membership and schedule permissions on the server. A member
> must only be able to change their own availability unless a separately
> approved administrative rule explicitly allows otherwise.
>
> Ensure closed schedules cannot be changed. Prevent duplicate
> availability. Handle timezone and daylight-saving behaviour correctly.
>
> Use efficient weekly queries and avoid N+1 queries. Do not add
> unrelated features or refactor unrelated code.
>
> Add backend tests for success cases, validation failures,
> authorization, cross-Group access, time boundaries, and schedule
> lifecycle.
>
> Run the relevant test suite, linting, and static checks. Fix failures
> caused by your changes. Do not claim tests passed unless you ran them
> and verified the result.
>
> Update the backend API and domain documentation. Report all changed
> files, migrations, commands, and test results.

### Required documentation updates

-   Backend API contract.
-   Domain model documentation.
-   Permission documentation.
-   Migration and rollback notes.
-   Backend test evidence.

Create:

`docs/playing_availability/PHASE_4_BACKEND_IMPLEMENTATION.md`

### Exit criteria

-   Backend implementation follows approved architecture.
-   Migrations and constraints are in place.
-   Authorization is tested.
-   API tests pass.
-   Documentation reflects actual implementation.

------------------------------------------------------------------------

## Phase 5 --- Frontend weekly timetable implementation

### Objective

Build the weekly timetable and member availability interactions.

### AI prompt

> Implement the frontend Weekly Playing Availability Timetable according
> to the approved product and technical specifications and the
> implemented backend API.
>
> Integrate the feature into the existing Group experience. Reuse
> current calendar components, hooks, API clients, UI primitives, and
> design tokens where appropriate.
>
> The main view must be a weekly calendar with days as columns and time
> slots as rows. Support previous/next week navigation and returning to
> the current week.
>
> Allow an eligible member to select and unselect multiple date/time
> slots. Clearly distinguish the current member's availability from
> aggregate availability. Show counts in the timetable and provide a way
> to inspect the names of available members for a selected slot.
>
> Do not label availability as confirmed attendance or a booking. Do not
> treat an unselected cell as an explicit unavailable response.
>
> Implement all loading, empty, error, closed, and permission states.
> Ensure responsive desktop/mobile behaviour and keyboard accessibility.
> Support the existing day and night themes.
>
> Avoid one API request per cell. Follow the API contract. Prevent
> accidental duplicate submissions and provide clear save feedback.
>
> Add or update frontend tests. Run the relevant tests, linting, type
> checks, and production build. Fix issues caused by the implementation.
>
> Do not change unrelated screens or introduce unrelated features.
> Update frontend documentation and report all changes and verification
> results.

### Required documentation

Create:

`docs/playing_availability/PHASE_5_FRONTEND_IMPLEMENTATION.md`

Include:

-   Components created or reused.
-   Routes and navigation changes.
-   API integration.
-   State and interaction design.
-   Responsive behaviour.
-   Accessibility.
-   Theme support.
-   Tests and build results.
-   Known limitations.

### Exit criteria

-   Weekly timetable works with real API data.
-   Members can manage their own availability.
-   Counts and member lists are correct.
-   Mobile and desktop layouts are usable.
-   Tests and production build pass.

------------------------------------------------------------------------

## Phase 6 --- End-to-end integration and quality assurance

### Objective

Verify the complete feature across both repositories.

### AI prompt

> Perform a complete integration and quality review of the Weekly
> Playing Availability Timetable across the BVBH API and frontend.
>
> Verify the approved acceptance criteria from Phase 1. Test the
> complete flow from schedule creation through multiple members
> selecting availability, aggregate counts, removing availability, and
> closing/reopening the schedule.
>
> Verify that non-members cannot view or modify schedules, users cannot
> change another player's availability, and closed schedules cannot be
> edited.
>
> Test week boundaries, timezone handling, daylight-saving transitions,
> mobile layouts, accessibility, error handling, and performance.
>
> Review database query behaviour and API payload size. Check for N+1
> queries and unnecessary frontend requests.
>
> Run all relevant backend and frontend test suites, linting, static
> checks, and production builds. Clearly separate tests that were run
> from tests that could not be run.
>
> Fix defects within the approved scope. Do not expand scope or add
> equipment, Court changes, recurring schedules, or game booking.
>
> Produce a QA report with evidence, results, defects, and any remaining
> risks.

### Required documentation

Create:

`docs/playing_availability/PHASE_6_QA_AND_INTEGRATION.md`

Include:

-   Acceptance criteria checklist.
-   End-to-end scenarios and results.
-   Backend and frontend test results.
-   Authorization and security results.
-   Timezone and date-boundary results.
-   Responsive and accessibility results.
-   Performance observations.
-   Defects fixed.
-   Known issues and remaining risks.

### Exit criteria

-   All critical acceptance criteria pass.
-   No known critical/high-severity defects remain.
-   Test results are documented accurately.
-   Product owner review is complete.

------------------------------------------------------------------------

## Phase 7 --- Final documentation and release readiness

### Objective

Prepare the feature for maintainers, deployment, and future extension.

### AI prompt

> Prepare the final technical and product documentation for the Weekly
> Playing Availability Timetable.
>
> Review the actual merged implementation rather than copying the
> original proposal. Ensure every document accurately reflects the final
> models, endpoints, permissions, frontend components, and behaviour.
>
> Document installation/migration, deployment ordering, rollback,
> configuration, operational considerations, and troubleshooting.
>
> Add a concise feature overview for future developers. Record deferred
> capabilities, including recurring weekly availability and possible
> Organisation-level schedules, without implementing them.
>
> Update relevant existing Group documentation and comments so Group is
> accurately described as a general-purpose player community, not only a
> coach-managed selection aid.
>
> Check for contradictions between new and existing documentation.
> Update or clearly supersede outdated material. Do not delete unrelated
> documentation.
>
> Produce a final release-readiness report and list any manual
> deployment steps.

### Required documentation

Create:

`docs/playing_availability/PHASE_7_RELEASE_READINESS.md`

Also ensure the following documents exist and are accurate:

-   `docs/playing_availability/README.md`
-   `docs/playing_availability/PHASE_0_REPOSITORY_DISCOVERY.md`
-   `docs/playing_availability/PHASE_1_PRODUCT_REQUIREMENTS_AND_UX.md`
-   `docs/playing_availability/PHASE_2_TECHNICAL_ARCHITECTURE.md`
-   `docs/playing_availability/PHASE_3_IMPLEMENTATION_PLAN.md`
-   `docs/playing_availability/PHASE_4_BACKEND_IMPLEMENTATION.md`
-   `docs/playing_availability/PHASE_5_FRONTEND_IMPLEMENTATION.md`
-   `docs/playing_availability/PHASE_6_QA_AND_INTEGRATION.md`
-   `docs/playing_availability/PHASE_7_RELEASE_READINESS.md`

The README should provide the feature overview, document index,
implementation status, and links to relevant API/frontend documentation.

### Exit criteria

-   Documentation matches the final implementation.
-   Deployment and rollback steps are clear.
-   Deferred features are recorded.
-   No unresolved critical release blocker remains.

------------------------------------------------------------------------

# 12. Cross-phase AI-agent operating instructions

Include these instructions in every implementation session.

## 12.1 Work in the correct repositories

-   Confirm the repository and branch before editing.
-   Do not assume the frontend and backend are in the same working
    directory.
-   Keep API and frontend contracts synchronised.
-   Do not push, merge, deploy, or change production configuration
    unless explicitly authorised.

## 12.2 Inspect before editing

-   Read relevant code before changing it.
-   Follow current conventions rather than imposing a new architecture.
-   Search for existing implementations before creating new components
    or services.
-   Avoid unrelated refactoring.
-   Do not overwrite user changes.

## 12.3 Documentation-first workflow

-   Complete and review the documentation for a phase before starting
    its implementation.
-   Update documentation when implementation decisions change.
-   If code and documentation disagree, inspect the implementation and
    correct the documentation.
-   Keep a decision log for changes to approved architecture or product
    requirements.

## 12.4 No invented assumptions

-   Do not invent routes, model names, fields, permission rules, or test
    commands.
-   Verify them in the repositories.
-   Mark unknowns as unknown.
-   Ask for approval when a decision changes scope or user-visible
    behaviour.
-   Do not silently resolve major product decisions.

## 12.5 Verification and reporting

At the end of each phase, report:

1.  What was completed.
2.  Files created or changed.
3.  Decisions made and why.
4.  Tests and commands executed.
5.  Exact test/build results.
6.  Known issues and risks.
7.  Whether the phase exit criteria were met.
8.  What approval or input is required before the next phase.

Never report a test, build, migration, or deployment as successful
unless it was actually executed and verified.

------------------------------------------------------------------------

# 13. Definition of done

The first release is complete when:

-   An eligible Group member can create a Playing Schedule.
-   Eligible members can open the schedule and navigate by week.
-   The main interface is a weekly timetable with days and times.
-   Members can mark multiple specific date/time slots as available.
-   Members can remove their own availability.
-   Each slot displays an accurate aggregate count.
-   Members can inspect who is available in a slot, subject to
    permissions.
-   Availability is clearly described as tentative availability, not
    confirmed attendance.
-   Closed schedules are read-only for ordinary members.
-   Server-side authorization prevents unauthorised access and changes.
-   Timezone and daylight-saving behaviour is correct and documented.
-   The interface is responsive and accessible.
-   Backend and frontend tests pass.
-   Documentation, migration, deployment, and rollback instructions are
    complete.
-   Existing Group behaviour remains intact.
-   No unapproved Court, equipment, recurring-schedule, or game-booking
    scope has been added.

------------------------------------------------------------------------

# 14. Future enhancements --- deliberately deferred

These ideas may be evaluated after the first release:

1.  Recurring weekly availability (for example, every Tuesday from 18:00
    to 20:00).
2.  Organisation-wide schedules.
3.  Schedules shared across selected Groups.
4.  Optional minimum-player indicators.
5.  Notifications when availability changes or a popular slot emerges.
6.  A way to turn an agreed availability slot into a separate game or
    event.
7.  Integration with BVBH calendar features.
8.  More advanced time-slot presets.

These are not requirements for the first release. Keep the initial data
model reasonably extensible, but do not build speculative infrastructure
for them.

------------------------------------------------------------------------

## Final instruction to the AI agent

Treat this document as the implementation brief, not permission to make
every product decision independently.

Start with **Phase 0 only**. Inspect both repositories and write the
Phase 0 discovery document. Then present the findings, identify
decisions that require approval, and wait for approval before moving to
Phase 1.

Do not start coding during discovery. Do not implement
Organisation-level ownership until it has been explicitly approved. Keep
the weekly date/time timetable at the centre of the design.
