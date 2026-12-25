# BeachVolleyballHub — Weekly Playing Availability Timetable

## Product definition, implementation plan, AI-agent prompts, and documentation requirements

**Status:** Approved implementation plan — schedule ownership, participation, identity, and capacity decisions recorded
**Product:** BeachVolleyballHub (BVBH)
**Repositories:**

- Frontend: https://github.com/romalopes/beachvolleyballhub_frontend
- API: https://github.com/romalopes/beachvolleyballhub_api

### Decision record — approved by the product owner

The following decisions were approved by the product owner and supersede the open questions of earlier drafts of this document:

| Decision | Approved value |
| --- | --- |
| Schedule ownership | Group or Organisation (exactly one owner per schedule) |
| Group schedule creation | Any active Group member |
| Organisation schedule creation | Any active Organisation member |
| Group schedule participants | All active Group members |
| Organisation schedule participants | All active Organisation members |
| Participant identity | Relationship with `Account` |
| Maximum participants | Configurable when creating a schedule |

**Important additional requirement:** the participant limit must be enforced by the API, not just the frontend. This plan also specifies what happens when the limit is reached, when someone withdraws, and when two members attempt to take the last available place simultaneously (section 4.4).

Treat these as fixed inputs for every phase. Do not reopen them during implementation. If implementation evidence shows that a decision is unsafe or impossible, stop and request an explicit owner decision instead of proceeding.

---

## 1. Objective

Build a shared **Weekly Playing Availability Timetable** that allows eligible members of a BeachVolleyballHub Group or Organisation to indicate when they are available to play beach volleyball.

The experience should resemble a shared weekly calendar or timetable, rather than a conventional event booking form or a simple poll containing a manually entered list of dates.

A member should be able to open a Group or Organisation timetable, navigate to a particular week, and select the hours or time slots during which they are available. Other eligible members can do the same. The timetable then aggregates the responses and makes it easy to see:

- How many players are available during each time slot.
- Which players are available during a selected time slot.
- Which days and times are likely to work for the group.
- Whether a schedule still has room for new participants when the creator has set a maximum number of participants.

Availability is an indication of possibility, not a confirmed commitment to attend a game. Once members identify a suitable time, they can coordinate the actual game separately.

The feature should support informal playing communities, not just coach-managed groups.

---
## 2. Product principles and scope

### 2.1 Core principles

1. **The weekly timetable is the primary interface.** Do not implement the feature as only a list of poll options.
2. **Availability is date-specific in the first release.** A member marks availability for a particular date and time.
3. **Members can select multiple time slots.**
4. **Availability is collaborative.** Members see aggregated availability from the other eligible members.
5. **Availability is not a booking or commitment.** Do not imply that a game is confirmed merely because several players are available.
6. **Groups are playing communities.** A Group is a general-purpose community of players and must not be treated only as a coach's player-selection tool.
7. **Ownership is Group or Organisation — exactly one owner.** Every Playing Schedule belongs to either a Group or an Organisation, never both and never neither (approved decision, section 4.2).
8. **Participation requires a logged account.** Availability is related to `Account`; accountless player records do not participate in this feature (approved decision, section 5.3).
9. **The participant limit is an API concern.** The maximum-participants rule, when set, is enforced by the API. Frontend indications are conveniences, never the enforcement point.
10. **Keep the first release focused.** Do not add equipment management, court-model changes, recurring schedules, payments, or a full event-booking lifecycle.
11. **Follow existing BVBH architecture and conventions.** Inspect the actual repositories before deciding implementation details.

### 2.2 In scope for the first release

- A Playing Schedule owned by a Group or by an Organisation (both owner types are approved for the first release).
- An optional maximum-participants restriction, configurable by the schedule creator at creation time and enforced by the API.
- Account-based participation: any logged account that is an eligible member of the owning Group or Organisation.
- Weekly calendar/timetable view.
- Week navigation.
- Date and time-slot availability.
- Members selecting and unselecting multiple slots.
- Aggregated availability counts.
- Display of the players available in a selected slot.
- Schedule creation, editing, closing, and reopening, subject to permissions.
- Clear distinction between available and unavailable/not selected.
- Responsive desktop and mobile layouts.
- Appropriate API authorization and validation.
- Tests, documentation, and migration/deployment instructions.

### 2.3 Explicitly out of scope for the first release

Do not implement these unless repository investigation identifies an existing dependency that makes a small change unavoidable. If so, explain it and request approval before expanding scope.

- Equipment inventory or equipment availability (balls, nets, lines, etc.).
- Changes or extensions to the existing `Court` model.
- Court booking or reservation.
- Confirmed game/event creation and attendance management.
- Recurring weekly availability rules.
- Paid events, payments, or subscriptions specific to this feature.
- Image or video attachments.
- Group chat or direct messaging.
- Automatic calendar invitations or external calendar synchronisation.
- Complex notification campaigns.
- Coach-only scheduling assumptions.
- Accountless player participation. Availability is always related to `Account`; no availability record may be created for, or require, an accountless player record.
- Per-slot participant limits. The approved maximum-participants rule applies to the schedule as a whole; per-slot caps and waitlists are future enhancements.

The feature may later link to an event or game, but that is not part of this implementation.

---
## 3. User experience

### 3.1 Entry point

Provide a clear entry point from the relevant Group page and from the relevant Organisation page. The precise placement should follow the current BVBH navigation and design system.

Potential label: **Playing Availability** or **Playing Timetable**.

Do not introduce a separate top-level navigation item unless the existing information architecture makes that necessary.

### 3.2 Schedule creation

An active Group member can create a schedule owned by a Group they actively belong to. An active Organisation member can create a schedule owned by an Organisation they actively belong to. The creation form must therefore include an owner selector that lists only the Groups and Organisations in which the current account is an active member.

The creator fills in:

- Title (required).
- Optional description or instructions.
- Owner: one eligible Group or Organisation (required).
- Start date / selected week, or an initial week range as supported by the design.
- Time-slot configuration (for example, hourly slots or a configurable interval).
- Optional opening and closing dates if consistent with existing application patterns.
- Optional maximum number of participants (blank means unlimited). When provided, it must be a positive whole number.

The schedule should present a weekly calendar. The creator should not need to manually create every date/time combination as a separate poll option.

The agent must inspect existing date/time and calendar conventions before choosing the data model and UI interaction.

### 3.3 Weekly timetable

The main view should display:

- Days of the week as columns.
- Times as rows.
- Date labels for each day.
- Availability information within each time cell.
- A clear indication of the current selected week.
- Previous-week and next-week navigation.
- A way to return to the current week.
- A clear indication of the schedule's open/closed state.
- When a participant cap is set, a clear indication of the current participant count and of whether the schedule is full.

The time range should be practical and configurable where appropriate. Avoid rendering an unnecessarily large 24-hour grid if the product's existing conventions support a sensible daily range.

The design must work on narrow screens. The agent should investigate the existing calendar components and decide whether to reuse or extend them. On mobile, a horizontally scrollable timetable, day-by-day layout, or another accessible responsive presentation may be appropriate. Document the decision and rationale.

### 3.4 Selecting availability

A member should be able to:

1. Select a date/time cell to mark themselves available.
2. Select multiple cells.
3. Select a continuous range if this can be implemented cleanly and accessibly.
4. Remove their availability from a previously selected cell.
5. Review their own selections clearly.
6. Save changes with clear success and error feedback.

The interaction should avoid accidental selection when the user is navigating or scrolling the calendar.

Do not interpret an unselected cell as a firm declaration that the player is unavailable. It means only that the player has not marked themselves available.

If the schedule has a participant cap that has already been reached, a member who is not yet a participant sees the timetable read-only with a clear "schedule is full" explanation. Existing participants keep the ability to edit and remove their own availability.

### 3.5 Aggregated availability

For each time slot, show the number of members who marked themselves available.

When a user selects or opens a slot, show the names of the available members, subject to the owner's existing visibility and membership rules.

Consider a simple visual scale for availability density, but ensure that colour is not the only way to communicate counts or state.

When a schedule has a maximum-participants limit, show the current participant count against the limit where space allows (for example "8 / 12 participants"), and never rely on colour alone to communicate that a schedule is full.

Do not invent a minimum player threshold as a hard-coded business rule. If a threshold is useful, make it an optional display/configuration decision and document it.

### 3.6 Availability status language

Use wording that does not imply a commitment:

- "Available" means the member may be able to play.
- "Not marked" means no availability response has been recorded for that slot.
- "Players available" is an aggregate count.
- Avoid labels such as "Confirmed", "Booked", or "Game scheduled" in this feature.

### 3.7 Schedule lifecycle

At minimum, support:

- Open: members can add or remove availability.
- Closed: members can view results but cannot change availability.

The creator and permitted administrators should be able to close and, if appropriate, reopen a schedule. A closed schedule that has reached its participant cap still displays counts and participants, subject to authorization.

The agent must inspect existing status conventions and permissions before finalising lifecycle rules.

---
## 4. Domain and ownership decisions

### 4.1 Existing Group concept

The Group domain should represent a general-purpose community of players. It can be:

- An independent playing group.
- A group associated with an Organisation.
- A social or informal community.
- A group used for organised activities.

Review and update outdated documentation, model comments, and code comments that describe Groups exclusively as coach-managed selection aids.

Do not change unrelated Group behaviour or membership rules as part of this feature.

### 4.2 Schedule ownership — approved: Option B

**Approved decision: Group or Organisation ownership.**

- A schedule belongs to either a Group or an Organisation — exactly one owner, never both and never neither.
- A Group schedule is available to eligible Group members.
- An Organisation schedule is available to eligible Organisation members, subject to the agreed permissions recorded in section 4.3.
- Clear ownership and participant eligibility rules are required; they are defined in section 4.4.

Group-only ownership (earlier Option A) and Organisation-only ownership (earlier Option C) were considered and are superseded by this decision. Organisation-level ownership no longer requires separate product-owner approval; it has been approved. What remains open is architectural, not product-related:

- Investigate whether ownership should be modelled with explicit `group_id` and `organisation_id` foreign keys plus a database constraint requiring exactly one owner, or with the project's established association patterns (for example, an existing polymorphic pattern) if repository inspection shows one is clearly preferable.
- Do not silently introduce a polymorphic association. Document the chosen approach and its rationale in Phase 2.

### 4.3 Approved product decisions (recorded)

| Decision | Approved answer |
| --- | --- |
| Is the first release Group-only, or should Organisation-level schedules also be included? | **Both.** Group-owned and Organisation-owned schedules ship in the first release. |
| If Organisation schedules are included, who can respond? | **All active Organisation members.** |
| If Organisation schedules are included, who can create them? | **Any active Organisation member.** |
| Should Group schedules be creatable by any active member, or only selected roles? | **Any active Group member** can create a Group schedule, and active Group members can respond. |
| Participant capacity | **When creating the schedule, the member can restrict the maximum number of participants** (rule defined in section 4.4). |

The agent must still verify these rules against the actual permission and membership implementations and report any security or product implications before implementing, but it must not reopen, reinterpret, or silently narrow these decisions.

---
### 4.4 Participant eligibility and the maximum-participants rule

**Eligibility (approved):**

- A Group-owned schedule may be viewed and responded to by all active members of the owning Group.
- An Organisation-owned schedule may be viewed and responded to by all active members of the owning Organisation.
- A member can create a schedule only inside a Group or Organisation in which they are an active member.
- Non-members have no access. Inactive or former members have no access unless the existing membership model already grants it.

**Maximum participants (approved decision; documented interpretation):**

- The cap is optional. A blank value means unlimited.
- A participant is an account with at least one availability record in the schedule.
- The cap limits the number of distinct participants who can record availability in the schedule.
- **The API is the enforcement point.** Frontend states such as a disabled timetable or a "full" badge are conveniences; they are never the mechanism that upholds the rule.
- **When the limit is reached:** members who are not yet participants cannot add availability. The API rejects the submission with a clear "schedule is full" error, and the timetable presents a read-only, clearly explained state. Existing participants can still edit and remove their own availability.
- **When someone withdraws:** removing the member's last availability record frees a participant place immediately. A freed place becomes available to new participants again, first-come, first-served.
- **When two members attempt to take the last place simultaneously:** enforcement must be atomic and race-safe — for example, a transaction that locks the schedule row, rechecks the current participant count, and inserts availability only if a place remains, or an equivalent conditional-update mechanism. The first transaction to commit wins; the loser receives the same clear "schedule is full" error. No combination of submissions may exceed the cap.
- The creator and permitted administrators may raise the cap at any time. Lowering the cap below the current number of participants must be rejected with a clear validation error.
- The creator and administrators are counted as participants like everyone else; there is no cap bypass in the first release.

Minor presentation details (exact wording, and where the participant count is displayed) may be refined during Phase 1, but the rule itself is approved.

---
## 5. Suggested domain model

These names are proposals only. Follow existing naming conventions after repository inspection.

### 5.1 PlayingSchedule

Represents a timetable owned by exactly one Group or one Organisation.

Potential attributes:

- `group_id` (nullable) — set when the owner is a Group.
- `organisation_id` (nullable) — set when the owner is an Organisation.
- A database-level constraint must require exactly one of the two owner references to be present.
- `created_by_id` — a reference to the creating `Account`, following the project's existing naming conventions (verify the actual column and association names in Phase 0).
- `title`.
- `description`.
- `status` (`open`, `closed`).
- `max_participants` — a nullable positive integer implementing the optional participant cap (approved decision, section 4.4).
- `timezone` if required by the existing date/time architecture.
- Timestamps.

The agent must inspect how the application stores account, profile, date, and time references. Do not assume a new user/profile relationship.

### 5.2 PlayingAvailability

Represents one member's availability for one date/time slot.

Potential attributes:

- `playing_schedule_id`.
- `account_id` — the participating account (approved decision, section 5.3).
- `starts_at` and `ends_at`, or a date plus start/end time, according to the established timezone strategy.
- Timestamps.

A unique database constraint should prevent duplicate availability records for the same account and slot.

Consider whether a separate `PlayingScheduleSlot` entity is needed. It may be useful if the system needs a stable set of shared time slots, but avoid unnecessary entities if availability can be represented safely and efficiently as date/time intervals.

### 5.3 Identity and participation

**Approved decision: availability and participation are related to `Account`.**

- Any logged account can participate in a schedule/timetable for which it is an eligible member — that is, an active member of the owning Group or an active member of the owning Organisation.
- Availability records must reference `Account`, not `PlayerProfile` and not any other identity model.
- Accountless player records do not participate in this feature. Do not create availability for accountless player records, and do not require or create accountless player records for this feature.
- Names shown in the timetable are resolved through the account's existing profile/display-name conventions discovered in Phase 0.
- Do not create a parallel player identity model.

The existing training domain uses `PlayerProfile` in participant records. Inspect it carefully so the new feature integrates cleanly with existing queries and interfaces, but the availability domain itself is Account-based as decided above.

### 5.4 Time and timezone correctness

This is a critical design concern.

- Inspect how existing events, training sessions, locations, and calendars store and display time.
- Establish whether a schedule is tied to a timezone.
- Ensure the same slot is displayed consistently to all participants.
- Handle daylight-saving transitions correctly.
- Validate that end time is after start time.
- Avoid ambiguous date-only/time-only conversions.
- Document the chosen storage and display strategy.

### 5.5 Data integrity

Consider and implement appropriate:

- Foreign keys, including both owner references.
- A check constraint (or equivalent mechanism) enforcing exactly one owner: `group_id` or `organisation_id` must be present, never both, never neither.
- Not-null constraints.
- Unique indexes, including the per-account, per-slot availability uniqueness rule.
- A check constraint or validation ensuring `max_participants` is null or a positive integer.
- Check constraints.
- Model validations.
- Referential deletion behaviour.
- Authorization checks, including membership checks for both owner types.
- Server-side, race-safe enforcement of the participant cap.

Do not rely solely on frontend validation.

---
## 6. API requirements

Inspect existing API routing, controllers, serializers, policies, service objects, and response conventions before designing endpoints.

The API should support the following capabilities, using the project's established REST conventions:

1. List schedules available to the current member, including eligible Group-owned schedules and Organisation-owned schedules, with owner information so the client can present them in context.
2. Create a schedule owned by a Group or an Organisation in which the current account is an active member, including the optional maximum-participants value.
3. Read schedule details and timetable availability for a requested week.
4. Update schedule metadata and lifecycle state, including raising the participant cap; lowering it below the current participant count must be rejected.
5. Retrieve or update the current member's availability for one or more slots. Adding availability must be rejected with a clear error when the schedule is full and the current account is not already a participant.
6. Remove the current member's availability from selected slots. Removing the last availability record frees the member's participant place immediately.
7. Retrieve aggregate counts and the eligible members available in a selected slot, subject to authorization.

### API design considerations

- **The API, not the frontend, is the enforcement point for the participant limit.** It must hold regardless of which client sends the request.
- Enforce the cap atomically so that concurrent submissions cannot exceed it: the first transaction to commit wins, and the loser receives a clear "schedule is full" error.
- Avoid N+1 queries when retrieving weekly availability and member names.
- Return only the data needed for the requested week.
- Do not expose availability to users who are not permitted to view the owning Group or Organisation.
- Enforce active membership and schedule status on the server, for both Group and Organisation ownership.
- Resolve the schedule's actual owner during authorization; do not allow an Organisation-owned schedule to be accessed or modified through a Group-only path, or vice versa.
- Prevent a user from changing another member's availability unless an explicit administrative capability is approved.
- Use transactions where a bulk availability update could partially fail.
- Make repeated requests safe and predictable, including repeated submissions when the schedule is at its participant cap.
- Return validation errors in the established API format, including cap-related errors such as "schedule is full" and "participant cap cannot be lowered below the current participant count".
- Consider pagination only where it is actually needed.
- Add appropriate indexes for schedule, date/time, owner, and account lookups.

The final endpoint contract, payload examples, and authorization rules must be documented before frontend implementation.

---
## 7. Frontend requirements

Inspect the existing React/Vite application and identify:

- Group and Organisation detail and navigation structure.
- Existing calendar components and hooks.
- Existing date/time utilities.
- API client conventions.
- State management conventions.
- Form and validation components.
- Responsive layout and accessibility patterns.
- Existing design-system tokens and day/night themes.

Reuse existing components where appropriate. Do not create a parallel calendar implementation without explaining why reuse is unsuitable.

### Creation form requirements

- The owner selector must list only the Groups and Organisations in which the current account is an active member.
- The optional maximum-participants input must accept a blank value (unlimited) or a positive whole number, with clear validation feedback.
- The form must make clear which owner the schedule will belong to before submission.

### Required UI states

- Loading timetable.
- Empty schedule / no availability yet.
- Current member's availability.
- Other members' availability.
- Slot selected / slot not selected.
- Saving / save failed / save succeeded.
- Schedule closed.
- Schedule full: the participant cap has been reached and the current member is not a participant.
- Submission rejected because the member lost the race for the last place, with a clear explanation and refreshed timetable.
- Withdrawal confirmed, including that a place has freed up.
- No permission / no longer a member.
- No schedules available.
- API/network failure.

Frontend cap-related states are conveniences only. They must reflect the API's decisions and must never be treated as the enforcement mechanism.

### Accessibility

- Keyboard-accessible slot selection.
- Clear focus states.
- Accessible names for date/time cells.
- Screen-reader-friendly availability counts and participant-cap information.
- Do not communicate availability, counts, or the full state solely through colour.
- Ensure touch targets are appropriate on mobile.
- Respect the existing day and night themes.

---
## 8. Permissions and security

Create a permission matrix before implementation. Because schedules can be owned by a Group or an Organisation, keep two matrices — one per owner type — and reconcile them with the current Group and Organisation permission implementations found in Phase 0.

### 8.1 Group-owned schedules

| Action | Schedule creator | Active Group member | Group administrator | Non-member |
| --- | --- | --- | --- | --- |
| View schedule | Yes | Yes | Yes | No |
| Create schedule | Yes (any active Group member may create) | Yes | Yes | No |
| Mark own availability | Yes | Yes, unless the schedule is full and they are not yet a participant | Yes, same rule | No |
| Remove own availability | Yes | Yes | Yes | No |
| Change another member's availability | No by default | No | Only if explicitly approved | No |
| Edit schedule metadata and participant cap | Yes, subject to rules | No | Subject to rules | No |
| Close/reopen schedule | Yes, subject to rules | No | Subject to rules | No |

### 8.2 Organisation-owned schedules

| Action | Schedule creator (any active Organisation member) | Active Organisation member | Organisation administrator | Non-member |
| --- | --- | --- | --- | --- |
| View schedule | Yes | Yes | Yes | No |
| Create schedule | Yes | Yes | Yes | No |
| Mark own availability | Yes, unless the schedule is full and they are not yet a participant | Yes, same rule | Yes, same rule | No |
| Remove own availability | Yes | Yes | Yes | No |
| Change another member's availability | No by default | No | Only if explicitly approved | No |
| Edit schedule metadata and participant cap | Yes, subject to rules | No | Subject to rules | No |
| Close/reopen schedule | Yes, subject to rules | No | Subject to rules | No |

If repository inspection shows that no administrator concept exists for an owner type, mark the corresponding cells "not applicable — verify in Phase 0" rather than inventing roles.

This is a starting matrix, not a substitute for checking current Group and Organisation permissions. Define how creator permissions behave if the creator leaves the Group or Organisation or loses their role. A reasonable default to evaluate in Phase 1: management rights follow active membership, and administrators inherit management when the creator is no longer an active member.

### 8.3 Security requirements

- Authorise every API action.
- Do not trust IDs, ownership claims, or membership claims supplied by the client.
- Prevent access through guessed schedule IDs.
- Validate schedule ownership and active membership for the actual owner type (Group or Organisation).
- Enforce the participant cap on the server, safely under concurrent submissions; the frontend must never be relied upon for this.
- Protect against mass assignment, including the owner references and `max_participants`.
- Ensure closed schedules cannot be changed.
- Ensure a member cannot submit availability for another account.
- Test cross-Group and cross-Organisation access explicitly, including attempts to reach an Organisation-owned schedule through Group paths and vice versa.

---
## 9. Performance and scalability

The weekly view should load only the data needed for the requested week.

Investigate:

- Expected Group and Organisation sizes.
- Number of schedules per Group and per Organisation.
- Number of slots and availability responses per week.
- Existing query and caching patterns.
- Whether aggregate counts should be calculated in SQL.
- Whether the participant-cap count can be maintained efficiently (a single counted query or a maintained counter) so the cap check does not introduce N+1 queries.
- Whether a single weekly endpoint is more efficient than multiple per-cell requests.

Avoid one API request per calendar cell. Prefer a weekly response containing the relevant slots, counts, and authorised member information.

Do not introduce caching or background jobs without evidence that they are necessary.

---
## 10. Testing strategy

### Backend tests

Cover:

- Schedule creation and validation for both owner types.
- The exactly-one-owner constraint: a schedule with both owners or with no owner must be invalid.
- Group ownership and membership.
- Organisation ownership and membership.
- Active versus inactive membership for both owner types.
- Permission matrix, including creator behaviour after leaving the owner.
- Participant cap: creation with and without a cap; boundary behaviour when the cap is reached; rejection of new participants with a clear error when full; existing participants can still edit and remove availability; withdrawal freeing a place; raising the cap; rejection of lowering the cap below the current participant count.
- Cap concurrency: two simultaneous submissions for the last place must not exceed the cap; the first to commit wins and the loser receives the "schedule is full" error.
- Weekly date boundaries.
- Timezone and daylight-saving behaviour.
- Availability creation, update, and removal.
- Duplicate prevention per account and slot.
- Closed schedule behaviour.
- Cross-owner access denial: Group members versus Organisation-owned schedules and vice versa.
- Account-based identity: availability is recorded against accounts; no `PlayerProfile` records are created or required.
- Aggregate counts and member lists.
- Bulk update transaction behaviour.
- Query performance / N+1 protection where supported by the project.

### Frontend tests

Cover:

- Schedule list and detail rendering for Group and Organisation contexts.
- Owner selection in the creation form, restricted to eligible Groups and Organisations.
- Optional maximum-participants input validation.
- Week navigation.
- Correct date labels.
- Selecting and unselecting slots.
- Multiple slot selection.
- Own availability versus other members' availability.
- Aggregate counts.
- Selected-slot member list.
- Schedule-full state for non-participants.
- Handling of the "schedule is full" API error when losing the race for the last place.
- Withdrawal feedback.
- Saving, loading, and error states.
- Closed schedule state.
- Permission restrictions.
- Responsive behaviour.
- Keyboard and accessibility behaviour.
- Day and night themes.

### Integration and end-to-end tests

Where the repository already has suitable infrastructure, test complete flows:

1. An active Group member creates a Group-owned schedule.
2. Another eligible Group member opens it.
3. Both select different time slots.
4. The timetable shows correct aggregate counts.
5. A member removes availability and the count updates correctly.
6. The schedule is closed; members can still view results but cannot change availability.
7. A non-member cannot access or modify the schedule.
8. An active Organisation member creates an Organisation-owned schedule; other active Organisation members respond; an account that is not an Organisation member cannot access it.
9. A capped schedule reaches its participant limit; a new member cannot add availability and sees a clear full message; an existing participant withdraws and the freed place allows the new member to join; the creator raises the cap and more members can participate.

Concurrent last-place submissions may be covered by backend/integration tests where a browser-level E2E race is impractical.

Do not introduce a new test framework without first evaluating the existing one.

---
# 11. Implementation phases and AI-agent prompts

The AI agent must complete the phases in order. It must not begin implementation before completing discovery, presenting the proposed design, and receiving approval for the phase outputs. The product decisions recorded in the Decision record and in sections 4.2–4.4 are already approved and must be treated as fixed inputs, not as open questions.

Each phase must produce the documentation described below.

### Phase 0 — Repository and domain discovery

#### Objective

Understand the current BVBH implementation and identify the correct integration points.

#### AI prompt

> You are working on BeachVolleyballHub, a Rails API and React/Vite frontend.
>
> Investigate the current implementation in both repositories:
>
> - https://github.com/romalopes/beachvolleyballhub_api
> - https://github.com/romalopes/beachvolleyballhub_frontend
>
> We want to introduce a Weekly Playing Availability Timetable. Eligible members should be able to navigate a weekly calendar and mark the date/time slots when they may be available to play. The timetable aggregates availability and displays the number and names of available players for each slot. Availability is not a confirmed commitment or a booking.
>
> The following product decisions are already approved and must be treated as fixed inputs, not as open questions:
>
> - A schedule belongs to either a Group or an Organisation (exactly one owner), and the first release includes both owner types.
> - Any active Group member can create a Group-owned schedule, and all active Group members can respond.
> - Any active Organisation member can create an Organisation-owned schedule, and all active Organisation members can respond.
> - When creating a schedule, the member may set an optional maximum number of participants, enforced by the API — not just the frontend.
> - Availability and participation are related to `Account`; any logged account that is an eligible member can participate. Accountless player records do not participate.
>
> Before proposing code changes, inspect the existing Group, GroupMembership, Organisation, OrganisationMembership, Account, PlayerProfile, TrainingSession, TrainingSessionParticipant, Location, Court, calendar, date/time, authorization, and API patterns.
>
> Groups are intended to be general-purpose player communities, including independent and Organisation-associated groups. Identify old comments or documentation that incorrectly describe Groups only as coach-managed selection aids.
>
> Pay particular attention to: how active membership is represented for Groups and for Organisations; how `Account` relates to profiles and display names; how a maximum-participants cap could be enforced atomically with the project's existing patterns (transactions, locks, counters, constraints); and whether the codebase has an established ownership pattern (explicit foreign keys versus polymorphic associations) that the schedule owner references should follow.
>
> Do not change the Court model. Do not design equipment management. Do not implement recurring availability or a confirmed game/event lifecycle.
>
> Identify existing frontend calendar components and determine whether they can be reused.
>
> Produce a factual discovery report with exact file paths, model relationships, routes, components, permissions, test frameworks, and relevant existing conventions. Distinguish verified facts from assumptions. Identify conflicts or outdated documentation.
>
> Do not modify application code in this phase.

#### Required documentation

Create:

`docs/playing_availability/PHASE_0_REPOSITORY_DISCOVERY.md`

Include:

- Repositories and branches inspected.
- Relevant models, migrations, associations, and constraints.
- Relevant controllers, routes, serializers, policies, and services.
- Existing Group and Organisation membership rules, including how active membership is determined for each.
- The `Account` model and its relationship to profiles and display names.
- The existing `PlayerProfile` usage in participant records, for integration awareness only.
- Existing calendar components and date/time utilities.
- Existing UI design and responsive conventions.
- Existing ownership/association patterns and transaction/locking patterns relevant to the approved exactly-one-owner rule and the race-safe participant cap.
- Existing tests and test commands.
- Relevant files and exact paths.
- Risks, gaps, assumptions, and unresolved questions (limited to minor interpretation details; the decisions in section 4.3 are approved).
- Explicit confirmation that Court and equipment are outside scope.

#### Exit criteria

- Both repositories have been inspected.
- Existing architecture is described accurately.
- No code has been changed.
- Any remaining open items are limited to the minor interpretation details listed in section 4.4.

---
### Phase 1 — Product requirements and UX specification

#### Objective

Turn the approved product concept into a precise, testable specification.

#### AI prompt

> Based on the approved discovery report, prepare the detailed product requirements and UX specification for the Weekly Playing Availability Timetable.
>
> The central interface must be a weekly timetable: days across the columns and time slots down the rows. Members can select multiple date/time slots for a specific week. The system displays aggregate counts and lets authorised members see who is available in a selected slot.
>
> The following decisions are approved and must be reflected, not re-evaluated: the first release supports Group-owned and Organisation-owned schedules; any active Group member can create Group schedules and all active Group members can respond; any active Organisation member can create Organisation schedules and all active Organisation members can respond; creators may set an optional maximum number of participants; participation is Account-based.
>
> The first release uses specific dates and times, not recurring weekly availability. A blank cell means no availability has been marked; it must not be presented as a definite declaration of unavailability. Availability must never be represented as a confirmed game or booking.
>
> Specify desktop and mobile interactions, week navigation, time-slot granularity, selection behaviour, saving behaviour, schedule lifecycle, empty/loading/error states, and accessibility.
>
> Specify the capacity UX precisely, following section 4.4: what members see when the schedule is full (and they are not yet participants); what a participant sees when withdrawing, including that a place frees up; and the error experience when a submission loses the race for the last available place. The frontend reflects API decisions; the API is the enforcement point.
>
> Specify the creation flow for both owner types, including the owner selector limited to eligible Groups and Organisations and the optional maximum-participants input.
>
> Refine only the minor presentation details left open in section 4.4 (wording and placement of participant-count and full-schedule messaging). Record any such refinements explicitly and do not reopen the approved decisions.
>
> Define the user stories and acceptance criteria for both owner types and for the participant-cap rule. Identify any remaining product decisions that require owner approval.
>
> Do not modify application code.

#### Required documentation

Create:

`docs/playing_availability/PHASE_1_PRODUCT_REQUIREMENTS_AND_UX.md`

Include:

- Problem statement and goals.
- Personas and user stories (Group member, Organisation member, schedule creator, administrator where applicable).
- Functional and non-functional requirements.
- Weekly timetable layout and interaction specification.
- Mobile and desktop behaviour.
- Time-slot granularity recommendation.
- Availability language and semantics.
- Schedule lifecycle.
- Ownership, eligibility, and the maximum-participants rule, including the full-schedule, withdrawal, and last-place-race experiences.
- Permissions and visibility requirements for both owner types.
- Empty, loading, success, and error states, including the full-schedule state.
- Accessibility requirements.
- Out-of-scope items.
- Acceptance criteria.
- Open questions and approval decisions (minor items only).

#### Exit criteria

- The weekly timetable is the primary interaction.
- Specific-date availability is clearly defined.
- Both owner types and the participant-cap rule are specified.
- No ambiguity between availability and commitment remains.
- Any remaining product decisions are recorded for approval, and the approved decisions have not been altered.

---
### Phase 2 — Technical architecture and data model

#### Objective

Design the backend and frontend integration before coding.

#### AI prompt

> Design the technical architecture for the approved Weekly Playing Availability Timetable requirements.
>
> Use the existing BVBH architecture and conventions discovered in Phase 0. Evaluate the appropriate models, associations, database constraints, API endpoints, serializers, authorization policies, frontend data flow, and calendar integration.
>
> Ownership is approved: a schedule belongs to exactly one Group or one Organisation, and both owner types ship in the first release. Prefer explicit `group_id` and `organisation_id` foreign keys with a database constraint requiring exactly one owner, unless repository inspection shows an established project pattern that is clearly preferable; if so, document why. Do not silently introduce a polymorphic association.
>
> Availability and participation are Account-based (approved). Follow existing account/display-name conventions for showing participant names, and do not create a duplicate player identity model or attach availability to `PlayerProfile`.
>
> Explicitly assess whether to use a separate schedule-slot model or store availability as date/time intervals. Recommend the simplest design that preserves data integrity and supports weekly aggregation.
>
> Design the optional maximum-participants cap so it is enforced by the API, atomically and race-safe under concurrent submissions. Specify precisely: what happens when the limit is reached (new participants rejected with a clear error; existing participants unaffected); what happens when someone withdraws (the last availability removal frees a place immediately); and what happens when two members attempt to take the last place simultaneously (for example a transaction that locks the schedule row, rechecks the participant count, and inserts only if a place remains — the first transaction to commit wins and the loser receives the clear "schedule is full" error). Define the validation behaviour for raising and lowering the cap and the API error contract for a full schedule.
>
> Define timezone storage and display behaviour, including daylight-saving transitions.
>
> Define API request/response examples and query strategy covering both owner types. Avoid one request per calendar cell and prevent N+1 queries.
>
> Include security and permission enforcement for both owner types. Do not rely on frontend checks.
>
> Do not modify application code.

#### Required documentation

Create:

`docs/playing_availability/PHASE_2_TECHNICAL_ARCHITECTURE.md`

Include:

- Architecture overview.
- Entity relationship diagram (Mermaid).
- Proposed model attributes and associations, including `max_participants` and the Account-based availability reference.
- Database constraints and indexes, including the exactly-one-owner constraint and the cap validation.
- Ownership and participant eligibility rules for both owner types.
- Participant-cap enforcement design: limit-reached, withdrawal, and concurrent last-place behaviour, with the chosen atomic mechanism.
- Timezone strategy.
- API endpoint specification.
- Request and response examples, including cap-related errors.
- Authorization matrix for both owner types.
- Error handling.
- Query and performance strategy.
- Frontend component/data architecture.
- Migration and rollback considerations.
- Alternatives considered and rationale, including the ownership-modelling decision.

#### Exit criteria

- Data model is internally consistent.
- API contract is documented for both owner types.
- Timezone strategy is explicit.
- The participant-cap enforcement design is explicit, race-safe, and API-side.
- Ownership, eligibility, and permission rules are documented and consistent with the approved decisions.
- No implementation has started.

---
### Phase 3 — Detailed implementation plan and task breakdown

#### Objective

Create a sequence of small, reviewable implementation tasks.

#### AI prompt

> Based on the approved Phase 0–2 documents, prepare a detailed implementation plan for both BVBH repositories.
>
> Break work into small tasks with dependencies, exact files expected to change, expected code changes, tests, and completion criteria.
>
> Separate database/model work, backend API and authorization, frontend timetable, integration, testing, and documentation.
>
> The plan must cover both owner types (Group-owned and Organisation-owned schedules), the optional maximum-participants cap with API-side enforcement (including limit-reached, withdrawal, and concurrent last-place behaviour), and the Account-based availability association.
>
> Identify migration ordering and deployment considerations. Include rollback instructions.
>
> Do not begin implementation. The product decisions recorded in section 4.3 are approved; do not mark them as blocked or unresolved. Only the minor interpretation details from section 4.4 may be flagged for owner confirmation.
>
> Ensure the plan does not include Court model changes, equipment management, recurring availability, accountless-player availability, per-slot caps, or a full game/event booking lifecycle.

#### Required documentation

Create:

`docs/playing_availability/PHASE_3_IMPLEMENTATION_PLAN.md`

Include:

- Task IDs and descriptions.
- Dependencies and execution order.
- Backend task list, including owner-type and cap-enforcement tasks.
- Frontend task list, including owner selection and the full-schedule state.
- Database migration plan, including the exactly-one-owner constraint and the `max_participants` column.
- Test plan, including cap concurrency tests.
- Documentation tasks.
- Deployment and rollback.
- Risks and mitigations.
- Definition of done for each task.

#### Exit criteria

- Every implementation task has a clear outcome.
- Dependencies are understood.
- Both repositories have coordinated task lists covering both owner types and the participant cap.
- Product owner approval is obtained before implementation.

---
### Phase 4 — Backend implementation

#### Objective

Implement the approved backend domain and API.

#### AI prompt

> Implement the backend portion of the Weekly Playing Availability Timetable according to the approved Phase 0–3 documents.
>
> Before each change, inspect the current code and follow established project patterns. Implement database migrations, models, validations, associations, indexes, constraints, API endpoints, serializers, authorization, and services as required by the approved architecture.
>
> Implement the approved ownership model: a schedule belongs to exactly one Group or one Organisation, enforced by a database constraint, with both owner types supported in this release.
>
> Implement availability as a relationship with `Account`, as approved. Do not attach availability to `PlayerProfile` and do not create accountless player records.
>
> Enforce membership and schedule permissions on the server for both owner types: active Group membership for Group-owned schedules and active Organisation membership for Organisation-owned schedules. A member must only be able to change their own availability unless a separately approved administrative rule explicitly allows otherwise.
>
> Implement the optional maximum-participants cap exactly as specified in section 4.4. The API is the enforcement point. Blank means unlimited; participation is first-come, first-served; new participants are rejected with a clear "schedule is full" error when the schedule is full, while existing participants can still edit and remove their own availability; removing the last availability record frees a place immediately; the cap can be raised at any time but cannot be lowered below the current participant count; enforcement must be atomic so that two concurrent submissions for the last place cannot overbook the schedule — the first transaction to commit wins and the loser receives the "schedule is full" error.
>
> Ensure closed schedules cannot be changed. Prevent duplicate availability. Handle timezone and daylight-saving behaviour correctly.
>
> Use efficient weekly queries and avoid N+1 queries. Do not add unrelated features or refactor unrelated code.
>
> Add backend tests for success cases, validation failures, authorization, cross-owner access, the participant cap including concurrent last-place submissions and withdrawal, time boundaries, and schedule lifecycle.
>
> Run the relevant test suite, linting, and static checks. Fix failures caused by your changes. Do not claim tests passed unless you ran them and verified the result.
>
> Update the backend API and domain documentation. Report all changed files, migrations, commands, and test results.

#### Required documentation updates

- Backend API contract, including both owner types and cap-related errors.
- Domain model documentation.
- Permission documentation for both owner types.
- Migration and rollback notes.
- Backend test evidence.

Create:

`docs/playing_availability/PHASE_4_BACKEND_IMPLEMENTATION.md`

#### Exit criteria

- Backend implementation follows approved architecture.
- Migrations and constraints are in place, including the exactly-one-owner constraint and the participant cap.
- The participant cap is enforced by the API and is race-safe under concurrent submissions.
- Authorization is tested for both owner types.
- API tests pass, including cap behaviour.
- Documentation reflects actual implementation.

---
### Phase 5 — Frontend weekly timetable implementation

#### Objective

Build the weekly timetable and member availability interactions.

#### AI prompt

> Implement the frontend Weekly Playing Availability Timetable according to the approved product and technical specifications and the implemented backend API.
>
> Integrate the feature into the existing Group and Organisation experiences, following the entry-point decisions from Phase 1. Reuse current calendar components, hooks, API clients, UI primitives, and design tokens where appropriate.
>
> The main view must be a weekly calendar with days as columns and time slots as rows. Support previous/next week navigation and returning to the current week.
>
> Implement the creation flow for both owner types: an owner selector limited to the Groups and Organisations in which the current account is an active member, and an optional maximum-participants input with validation feedback.
>
> Allow an eligible member to select and unselect multiple date/time slots. Clearly distinguish the current member's availability from aggregate availability. Show counts in the timetable and provide a way to inspect the names of available members for a selected slot.
>
> When a schedule has a participant cap, display the current participant count against the cap and implement the schedule-full state for members who are not yet participants, using the wording approved in Phase 1. Existing participants must retain the ability to edit and remove their own availability. Handle API cap errors clearly: if a submission is rejected because the member lost the race for the last place, explain it and refresh the timetable; confirm withdrawals, including that a place has freed up. These states reflect API decisions; the frontend is not the enforcement point.
>
> Do not label availability as confirmed attendance or a booking. Do not treat an unselected cell as an explicit unavailable response.
>
> Implement all loading, empty, error, closed, full, and permission states. Ensure responsive desktop/mobile behaviour and keyboard accessibility. Support the existing day and night themes.
>
> Avoid one API request per cell. Follow the API contract. Prevent accidental duplicate submissions and provide clear save feedback, including clear handling of cap-related API errors.
>
> Add or update frontend tests, covering both owner types, the cap/full state, cap-error handling, withdrawal feedback, and the owner selector. Run the relevant tests, linting, type checks, and production build. Fix issues caused by the implementation.
>
> Do not change unrelated screens or introduce unrelated features. Update frontend documentation and report all changes and verification results.

#### Required documentation

Create:

`docs/playing_availability/PHASE_5_FRONTEND_IMPLEMENTATION.md`

Include:

- Components created or reused.
- Routes and navigation changes for Group and Organisation contexts.
- API integration, including cap-related error handling.
- State and interaction design.
- Creation form behaviour, including the owner selector and the optional participant cap.
- Responsive behaviour.
- Accessibility.
- Theme support.
- Tests and build results.
- Known limitations.

#### Exit criteria

- Weekly timetable works with real API data for both owner types.
- Members can manage their own availability.
- Counts, member lists, and participant-cap behaviour are correct.
- Mobile and desktop layouts are usable.
- Tests and production build pass.

---
### Phase 6 — End-to-end integration and quality assurance

#### Objective

Verify the complete feature across both repositories.

#### AI prompt

> Perform a complete integration and quality review of the Weekly Playing Availability Timetable across the BVBH API and frontend.
>
> Verify the approved acceptance criteria from Phase 1. Test the complete flows for both owner types: schedule creation through multiple members selecting availability, aggregate counts, removing availability, and closing/reopening the schedule.
>
> Verify the participant cap end to end, as an API-side rule: schedules created with and without a cap; new participants blocked with a clear "schedule is full" message once the cap is reached; existing participants still able to edit and remove availability; withdrawal freeing a place and new members then able to join; the cap raised and lowered according to the approved rule; and race-safety when two members attempt to take the last place simultaneously (no overbooking; the loser receives the clear error).
>
> Verify that non-members cannot view or modify schedules for either owner type, users cannot change another member's availability, Group members cannot reach Organisation-owned schedules through Group paths (and vice versa), and closed schedules cannot be edited.
>
> Verify that availability is Account-based and that no `PlayerProfile` or accountless player records are created by the feature.
>
> Test week boundaries, timezone handling, daylight-saving transitions, mobile layouts, accessibility, error handling, and performance.
>
> Review database query behaviour and API payload size. Check for N+1 queries and unnecessary frontend requests, including the participant-cap count.
>
> Run all relevant backend and frontend test suites, linting, static checks, and production builds. Clearly separate tests that were run from tests that could not be run.
>
> Fix defects within the approved scope. Do not expand scope or add equipment, Court changes, recurring schedules, accountless-player availability, per-slot caps, or game booking.
>
> Produce a QA report with evidence, results, defects, and any remaining risks.

#### Required documentation

Create:

`docs/playing_availability/PHASE_6_QA_AND_INTEGRATION.md`

Include:

- Acceptance criteria checklist.
- End-to-end scenarios and results for Group-owned and Organisation-owned schedules.
- Participant-cap results: limit reached, withdrawal, and concurrent last-place submissions.
- Backend and frontend test results.
- Authorization and security results across owner types.
- Timezone and date-boundary results.
- Responsive and accessibility results.
- Performance observations.
- Defects fixed.
- Known issues and remaining risks.

#### Exit criteria

- All critical acceptance criteria pass.
- No known critical/high-severity defects remain.
- Both owner types and the participant-cap rule behave as approved, with API-side enforcement verified.
- Test results are documented accurately.
- Product owner review is complete.

---
### Phase 7 — Final documentation and release readiness

#### Objective

Prepare the feature for maintainers, deployment, and future extension.

#### AI prompt

> Prepare the final technical and product documentation for the Weekly Playing Availability Timetable.
>
> Review the actual merged implementation rather than copying the original proposal. Ensure every document accurately reflects the final models, endpoints, permissions, frontend components, and behaviour.
>
> Document the approved ownership model (Group-owned and Organisation-owned schedules with exactly one owner), the eligibility rules from section 4.4, the optional maximum-participants rule and its API-side enforcement (including limit-reached, withdrawal, and concurrent last-place behaviour), and the Account-based participation model.
>
> Document installation/migration, deployment ordering, rollback, configuration, operational considerations, and troubleshooting.
>
> Add a concise feature overview for future developers. Record deferred capabilities, including recurring weekly availability, per-slot participant limits and waitlists, and schedules shared across selected Groups, without implementing them.
>
> Update relevant existing Group and Organisation documentation and comments so Groups are accurately described as general-purpose player communities, not only as coach-managed selection aids.
>
> Check for contradictions between new and existing documentation. Update or clearly supersede outdated material. Do not delete unrelated documentation.
>
> Produce a final release-readiness report and list any manual deployment steps.

#### Required documentation

Create:

`docs/playing_availability/PHASE_7_RELEASE_READINESS.md`

Also ensure the following documents exist and are accurate:

- `docs/playing_availability/README.md`
- `docs/playing_availability/PHASE_0_REPOSITORY_DISCOVERY.md`
- `docs/playing_availability/PHASE_1_PRODUCT_REQUIREMENTS_AND_UX.md`
- `docs/playing_availability/PHASE_2_TECHNICAL_ARCHITECTURE.md`
- `docs/playing_availability/PHASE_3_IMPLEMENTATION_PLAN.md`
- `docs/playing_availability/PHASE_4_BACKEND_IMPLEMENTATION.md`
- `docs/playing_availability/PHASE_5_FRONTEND_IMPLEMENTATION.md`
- `docs/playing_availability/PHASE_6_QA_AND_INTEGRATION.md`
- `docs/playing_availability/PHASE_7_RELEASE_READINESS.md`

The README should provide the feature overview, document index, the approved decision summary from this plan, implementation status, and links to relevant API/frontend documentation.

#### Exit criteria

- Documentation matches the final implementation.
- The approved ownership, eligibility, capacity, and identity decisions are documented accurately.
- Deployment and rollback steps are clear.
- Deferred features are recorded.
- No unresolved critical release blocker remains.

---
# 12. Cross-phase AI-agent operating instructions

Include these instructions in every implementation session.

## 12.1 Work in the correct repositories

- Confirm the repository and branch before editing.
- Do not assume the frontend and backend are in the same working directory.
- Keep API and frontend contracts synchronised.
- Do not push, merge, deploy, or change production configuration unless explicitly authorised.

## 12.2 Inspect before editing

- Read relevant code before changing it.
- Follow current conventions rather than imposing a new architecture.
- Search for existing implementations before creating new components or services.
- Avoid unrelated refactoring.
- Do not overwrite user changes.

## 12.3 Documentation-first workflow

- Complete and review the documentation for a phase before starting its implementation.
- Update documentation when implementation decisions change.
- If code and documentation disagree, inspect the implementation and correct the documentation.
- Keep a decision log for changes to approved architecture or product requirements.

## 12.4 No invented assumptions, no reopened decisions

- Do not invent routes, model names, fields, permission rules, or test commands.
- Verify them in the repositories.
- Mark unknowns as unknown.
- Ask for approval when a decision changes scope or user-visible behaviour.
- Do not silently resolve major product decisions.
- The decisions recorded in the Decision record and in section 4.3 are approved product decisions. Do not reopen them. If implementation evidence shows a decision is unsafe or impossible, stop and request an explicit owner decision instead of proceeding or improvising.

## 12.5 Verification and reporting

At the end of each phase, report:

1. What was completed.
2. Files created or changed.
3. Decisions made and why.
4. Tests and commands executed.
5. Exact test/build results.
6. Known issues and risks.
7. Whether the phase exit criteria were met.
8. What approval or input is required before the next phase.

Never report a test, build, migration, or deployment as successful unless it was actually executed and verified.

---
# 13. Definition of done

The first release is complete when:

- An active Group member can create a Group-owned Playing Schedule, and an active Organisation member can create an Organisation-owned Playing Schedule.
- Every schedule has exactly one owner: a Group or an Organisation, enforced by the database.
- Eligible members can open the schedule and navigate by week.
- The main interface is a weekly timetable with days and times.
- Members can mark multiple specific date/time slots as available.
- Availability is recorded against the member's account.
- Members can remove their own availability.
- Each slot displays an accurate aggregate count.
- Members can inspect who is available in a slot, subject to permissions.
- A creator-defined optional participant cap is enforced by the API: new participants are blocked with a clear message when the schedule is full, existing participants can still manage their own availability, withdrawal frees a place immediately, and concurrent submissions for the last place cannot overbook the schedule.
- The cap cannot be lowered below the current participant count.
- Availability is clearly described as tentative availability, not confirmed attendance.
- Closed schedules are read-only for ordinary members.
- Server-side authorization prevents unauthorised access and changes for both owner types.
- Timezone and daylight-saving behaviour is correct and documented.
- The interface is responsive and accessible.
- Backend and frontend tests pass.
- Documentation, migration, deployment, and rollback instructions are complete.
- Existing Group behaviour remains intact.
- No unapproved Court, equipment, recurring-schedule, accountless-player, or game-booking scope has been added.

---

# 14. Future enhancements — deliberately deferred

These ideas may be evaluated after the first release:

1. Recurring weekly availability (for example, every Tuesday from 18:00 to 20:00).
2. Per-slot participant limits and waitlists for full schedules.
3. Schedules shared across selected Groups.
4. Optional minimum-player indicators.
5. Notifications when availability changes or a popular slot emerges.
6. A way to turn an agreed availability slot into a separate game or event.
7. Integration with BVBH calendar features.
8. More advanced time-slot presets.

Organisation-level schedules were deferred in earlier drafts of this plan but are now approved for the first release (section 4.3).

These are not requirements for the first release. Keep the initial data model reasonably extensible, but do not build speculative infrastructure for them.

---

## Final instruction to the AI agent

Treat this document as the implementation brief, not permission to make every product decision independently.

The decisions in the Decision record and in sections 4.2–4.4 are approved. Do not reopen them. If implementation evidence makes any of them unsafe or impossible, stop and request an explicit owner decision.

Start with **Phase 0 only**. Inspect both repositories and write the Phase 0 discovery document. Then present the findings, list any remaining minor interpretation details from section 4.4, and wait for approval before moving to Phase 1.

Do not start coding during discovery. Keep the weekly date/time timetable at the centre of the design.
