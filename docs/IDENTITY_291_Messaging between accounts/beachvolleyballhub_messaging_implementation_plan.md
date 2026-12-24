# BeachVolleyballHub --- Messaging Feature Implementation Plan

**Status:** Implemented (Phases 0--6 complete; see the implementation record
below and the `PHASE_*.md` documents in this folder)\
**Product area:** Social / Communication\
**Primary implementation:** Rails API + React/Vite frontend\
**Scope:** Text-only private messaging and group-owner announcements\
**Out of scope:** Image/video attachments and member-to-member group
chat in this implementation

------------------------------------------------------------------------

## 0. Implementation record (added after delivery)

The feature has been implemented against the verified repository patterns
described in `PHASE_00_DISCOVERY_AND_DESIGN.md`. Summary:

- **Domain:** `Conversation`, `ConversationParticipant`, `Message`,
  `GroupAnnouncement` (`db/migrate/20261223000000_create_messaging_tables.rb`),
  with the canonical participant-pair unique index preventing duplicate
  one-to-one conversations at the database level.
- **API:** `/api/v1/conversations` (+ `unread_total`, `mark_read`, nested
  `messages`), `/api/v1/messages/:id` (edit / soft-delete), and
  `/api/v1/groups/:group_id/announcements` (+ `/api/v1/group_announcements/:id`).
- **Authorization:** `ConversationPolicy`, `MessagePolicy`,
  `GroupAnnouncementPolicy`; owner-only publishing re-checked in
  `GroupAnnouncements::Publish` on every request.
- **Notifications:** `message.received` and `group.announcement` events through
  the existing `Notifications::Publisher` / `WorkflowEvents`; announcement
  fan-out runs in `GroupAnnouncementFanoutJob` (idempotent, batched,
  membership re-resolved at delivery, author excluded).
- **Real-time:** `ConversationChannel` and `GroupAnnouncementChannel`
  (subscription-authorized), production transport `solid_cable`; the SPA falls
  back to API polling, and persistence never depends on the socket.
- **Frontend:** `/messages` inbox, `/messages/:conversationId` thread, and an
  announcements section embedded in the group screen; unread badge in the
  sidebar; text-only by design throughout.
- **Verification:** 95 messaging backend tests passing; full SPA suite
  178 files / 1565 tests passing; Rubocop clean on all messaging files;
  `tsc -b` clean. The 28 failures observed in the full backend suite were
  verified pre-existing on a clean tree (weather advisor, ranking
  consolidations, locations, invoices PDF, sluggable) and are unrelated.

The open product decisions from §13 were resolved with the defaults recorded
in `PHASE_00_DISCOVERY_AND_DESIGN.md` §3; none were silently decided against
the plan's recommendations.

------------------------------------------------------------------------

## 1. Executive summary

Introduce a **Messages** feature to BeachVolleyballHub (BVB Hub),
inspired by Instagram Direct, with two capabilities:

1.  **Private conversations:** one-to-one text conversations between
    permitted BVB Hub accounts.
2.  **Group announcements:** the owner of an existing BVB Hub Group can
    publish a text announcement that is visible to all members of that
    group. Members receive an in-app notification and, where supported
    by the existing notification system, a push notification.

Both capabilities should use a coherent messaging domain and user
experience, while preserving their different permissions and interaction
rules.

The implementation must be delivered in phases. Before coding, the AI
development agent must inspect the current repositories and existing
domain, authorization, notification, frontend, testing, and deployment
patterns. The plan below is a target design, not permission to assume
that every named class or service already exists.

## 2. Product goals

-   Give BVB Hub members a familiar, simple way to contact one another.
-   Let group owners communicate important information to all members.
-   Reuse existing accounts, profiles, groups, memberships, blocking,
    notification, and file-storage infrastructure where appropriate.
-   Provide reliable unread counts and read state.
-   Protect private conversations and group announcements with
    server-side authorization.
-   Keep the initial feature text-only and responsive on desktop and
    mobile/PWA.
-   Leave a clean path for future group conversations without
    implementing them now.

### 2.1 Success criteria

-   An eligible user can start or continue a one-to-one conversation.
-   A user cannot read or send messages in a conversation unless
    authorized.
-   A group owner can publish an announcement to the correct group.
-   All eligible group members can see the announcement and receive an
    in-app notification.
-   A user who joins later does not automatically receive notifications
    for historical announcements; the product must define whether they
    can see historical announcements.
-   A user who leaves a group no longer receives new group
    announcements.
-   Unread state, read state, and notification state behave
    consistently.
-   No image or video upload, attachment, preview, or media-sharing UI
    is introduced.
-   Automated tests cover authorization, membership changes, unread
    state, and notification fan-out.
-   Existing BVB Hub functionality remains unaffected.

## 3. Scope and non-goals

### 3.1 Included

**Private messaging** - One-to-one text conversations. -
Inbox/conversation list. - Search or filter conversations, subject to
existing frontend patterns. - Text message history, timestamps, sender
identity, and pagination. - Unread indicators and read receipts. - Reply
to a message (optional implementation detail within the private
messaging phase). - Edit and delete own messages, subject to defined
rules. - Mute/archive conversation if supported by the agreed product
scope and schedule. - Block/report integration using existing BVB Hub
capabilities, if present.

**Group announcements** - Group owner can compose and publish a text
announcement. - Announcement is associated with the existing Group
record. - Current eligible group members can view the announcement. -
In-app notifications are generated for recipients. - Announcement
history is available from the group messaging/announcements area. -
Owner-only publishing permission is enforced by the API, not just hidden
in the UI.

**Shared foundations** - Account-based sender and participant
identity. - Authorization and privacy controls. - Notification
integration. - Real-time delivery or refresh strategy based on the
existing stack. - Tests, documentation, observability, and rollout
controls.

### 3.2 Explicitly excluded

-   Image, video, audio, document, or other file attachments.
-   Sending media from device camera or gallery.
-   Member-to-member group chat.
-   Public channels, forums, or discussion boards.
-   Message forwarding.
-   Voice or video calls.
-   End-to-end encryption unless separately researched and approved.
-   External SMS or email delivery of message content.
-   Paid messaging features.
-   Message search across all message bodies unless separately approved.

Do not add ActiveStorage associations or R2 upload work for this
feature. Do not add attachment buttons, media pickers, upload endpoints,
or media-related placeholders.

## 4. Product rules and decisions to confirm

The agent must verify these against existing BVB Hub rules and record
any conflict before implementation.

### 4.1 Identity

-   Use the existing `Account` as the authentication and message-sender
    identity.
-   Do not introduce a separate messaging user or duplicate profile
    identity.
-   Display the appropriate existing public profile name and avatar.
-   Do not assume that `PlayerProfile` or `CoachProfile` is the account
    identity; inspect the actual associations.

### 4.2 Private conversation permissions

Recommended initial policy: - Authenticated, active accounts may start a
private conversation with another eligible account. - A user cannot
message an account they have blocked or that has blocked them. - Apply
any existing account status, moderation, age, or role restrictions
discovered in the codebase. - Do not assume the follow/friend
relationship is a prerequisite unless the product owner explicitly
chooses that policy. - Prevent duplicate active one-to-one conversations
between the same two accounts, unless existing product conventions
require otherwise. - A conversation must have exactly two distinct
participants in the initial private messaging scope.

**Decision required:** Whether users can restrict incoming messages to
everyone, followed accounts, friends, or nobody. If no existing
preference model exists, implement the simplest safe default and
document it; do not invent a broad settings subsystem without approval.

### 4.3 Group announcement permissions

-   Only the current owner of a Group may publish announcements.
-   Verify how group ownership is represented in the current domain. Do
    not assume a `group.owner_id` column.
-   If ownership can be transferred, the current owner is the only
    account authorized to publish after transfer.
-   A group announcement is not a private conversation and should not
    appear as a one-to-one DM.
-   Members can read announcements for groups they are currently
    entitled to access.
-   Members cannot reply to an announcement in this implementation.
-   Do not grant all group members permission to publish merely because
    they are members.
-   If a group has no valid owner, publishing is unavailable and the UI
    should explain the state.
-   Define and test how moderators/admins interact with owner-only
    permission. Do not silently broaden the rule.

### 4.4 Membership snapshot and history

Recommended behaviour: - The announcement is stored once against the
Group, not copied into separate message rows for every member. - At
publish time, determine the eligible recipients and create notification
records for those members. - A member joining later can see historical
announcements only if they have access to the group's announcement
history under the group's existing membership/privacy rules. Recommended
default: current members can view the group's historical
announcements. - A member leaving the group does not receive future
announcements and cannot access restricted group content after leaving,
subject to existing group access policy. - A member removed from a group
must not continue receiving future announcement notifications. - Avoid
retaining a stale recipient list as the sole authorization source.

### 4.5 Message lifecycle

Define and document: - Whether users can edit their own private messages
and the allowed time window. - Whether deleting a message is soft
deletion and what other participants see. - Whether deleting a
conversation only hides it for the requesting participant. - Whether an
owner can edit or delete a group announcement after publication. - What
happens to announcements if a group is archived or deleted. - Whether
moderation staff can hide or remove abusive content.

Recommended defaults: - Private-message deletion is a per-user hide or a
clearly labelled soft-delete, not an ambiguous global delete. - Group
announcement edits retain an `edited_at` timestamp. - Group announcement
removal is auditable and does not silently erase notification history. -
Do not permanently destroy records merely because a user archives a
conversation.

## 5. UX and navigation

The design should follow the existing BVB Hub design system and the
approved day/night theme direction. Avoid introducing a separate visual
language.

### 5.1 Messages entry point

Inspect current global navigation and responsive layouts. Add a Messages
entry point that: - Is discoverable on desktop and mobile. - Shows an
unread badge where appropriate. - Does not overcrowd the existing
navigation. - Uses existing icon, spacing, typography, and theme tokens.

### 5.2 Inbox

Display: - Other participant's avatar and display name. - Last message
preview. - Last activity time. - Unread state. - Muted or archived state
if implemented. - Empty state with a clear action to start a
conversation.

Use stable pagination and avoid loading all historical messages at once.

### 5.3 Private conversation

Display: - Participant identity and profile link. - Chronological text
messages. - Sender distinction. - Timestamps. - Read state where
appropriate. - Text composer and send action. - Loading, sending,
failure, and retry states. - Empty conversation state.

Do not show image, video, file, attachment, camera, gallery, or upload
controls.

### 5.4 Group announcements

Add an announcements area to the relevant Group page or group
navigation, following current group UX conventions.

For the owner: - Show a **Send announcement** action. - Provide a
text-only composer. - Show a confirmation or clear success state after
publishing. - Show validation and failure states.

For members: - Show announcement history in chronological order. -
Clearly identify the group and owner/sender. - Show publication time and
edited state. - Show unread announcement state if supported. - Do not
show a reply composer.

### 5.5 Accessibility and responsive behaviour

-   Keyboard-accessible navigation and composer.
-   Visible focus states.
-   Semantic labels for controls.
-   Screen-reader announcements for send failures and new messages where
    feasible.
-   Adequate contrast in day and night themes.
-   Responsive layout for narrow mobile screens and desktop.
-   Do not rely on colour alone for unread/read status.

## 6. Target architecture

The agent must validate this against existing conventions before
implementation.

### 6.1 Domain model direction

A possible model structure is:

**Conversation** - Represents a private one-to-one conversation in the
initial release. - Has many participants and messages. - Stores
timestamps needed for inbox ordering.

**ConversationParticipant** - Joins an Account to a Conversation. -
Stores participant-specific state such as `last_read_at`, `archived_at`,
or `muted_at`, if those features are implemented. - Enforces one
participation row per account per conversation.

**Message** - Belongs to a Conversation. - Has one sender Account. -
Stores text body and lifecycle timestamps. - Does not have attachments
in this implementation.

**GroupAnnouncement** - Belongs to the existing Group. - Has an author
Account. - Stores text body and lifecycle timestamps. - Is not modelled
as a private Conversation. - Has a separate notification fan-out to
eligible members.

**Notification** - Reuse the existing notification model/service if one
exists. - A notification should reference the relevant message or
announcement using the established polymorphic or typed-reference
pattern. - Do not build a second notification system.

A separate `GroupAnnouncement` model is recommended because an
announcement has different permissions, visibility, and reply behaviour
from a private conversation. If the current codebase has a strong
existing polymorphic message architecture, the agent may propose an
alternative, but must document the trade-offs before changing the
design.

### 6.2 Illustrative relationships

``` mermaid
erDiagram
    Account ||--o{ ConversationParticipant : participates
    Conversation ||--o{ ConversationParticipant : has
    Conversation ||--o{ Message : contains
    Account ||--o{ Message : sends
    Group ||--o{ GroupAnnouncement : contains
    Account ||--o{ GroupAnnouncement : authors
    Account ||--o{ Notification : receives

    Conversation {
      bigint id
      datetime last_message_at
      datetime created_at
      datetime updated_at
    }

    ConversationParticipant {
      bigint id
      bigint conversation_id
      bigint account_id
      datetime last_read_at
      datetime archived_at
      datetime muted_at
    }

    Message {
      bigint id
      bigint conversation_id
      bigint sender_id
      text body
      datetime edited_at
      datetime deleted_at
      datetime created_at
    }

    GroupAnnouncement {
      bigint id
      bigint group_id
      bigint author_id
      text body
      datetime edited_at
      datetime deleted_at
      datetime created_at
    }
```

This is illustrative only. The agent must align naming, foreign keys,
constraints, and associations with the repository's existing Rails
conventions.

### 6.3 Database and integrity requirements

Consider and justify: - Foreign keys for all relationships. - Unique
index for `(conversation_id, account_id)` in participants. -
Database-level protection against duplicate active one-to-one
conversations, using a suitable canonical participant-pair strategy. -
Indexes for inbox ordering, conversation message pagination, group
announcement ordering, and notification lookup. - Non-null constraints
for required sender, group, conversation, and body fields. - Body length
limits enforced in both API validation and database where practical. -
Consistent timezone handling. - Transactional creation of a message and
its associated notification/job scheduling. - Safe handling of
concurrent sends and group membership changes.

Do not rely only on Rails validations for critical uniqueness or
referential integrity.

### 6.4 API and authorization

Follow existing API versioning, serializers, error formats,
authentication, and policy patterns.

Possible endpoint capabilities (adapt route names to repository
conventions):

**Private messaging** - List current user's conversations. - Create or
find a one-to-one conversation. - Read a conversation and paginated
messages. - Send a text message. - Mark a conversation as read. - Edit
or delete an eligible own message. - Archive or mute a conversation if
included.

**Group announcements** - List announcements for a group. - Publish an
announcement as the current group owner. - Edit or remove an
announcement as permitted by policy. - Mark announcements as read if a
per-user read model is adopted.

Every endpoint must enforce authorization server-side. Never trust a
client-supplied sender ID, participant ID, group owner ID, or recipient
list.

### 6.5 Real-time delivery

Inspect the current Rails Action Cable configuration and deployment
constraints before deciding how to deliver live updates.

Preferred progression: 1. Implement reliable persisted API behaviour
first. 2. Add Action Cable or the existing real-time mechanism if it is
operationally supported. 3. Ensure the UI still works through normal API
refresh/revalidation when real-time delivery is unavailable.

Do not assume in-memory pub/sub is safe across multiple web processes or
instances. Verify the configured production adapter and deployment
topology. Do not make real-time delivery a prerequisite for message
persistence.

### 6.6 Notifications

-   Reuse BVB Hub's existing notification infrastructure.
-   Create in-app notifications for new private messages and group
    announcements.
-   Respect user notification preferences where they already exist.
-   Avoid notifying the sender about their own message.
-   Avoid duplicate notifications on retries.
-   Use background jobs for fan-out when appropriate.
-   Keep notification content concise and avoid exposing private message
    text in inappropriate contexts.
-   Push notification delivery can use existing PWA infrastructure if
    available; otherwise document it as a later enhancement.
-   A failed push notification must not roll back a successfully
    persisted message or announcement.

For group announcements, avoid synchronous per-member work that could
make publishing slow for large groups. Use an idempotent job or batching
strategy consistent with the existing job system.

### 6.7 Abuse prevention and security

-   Apply authentication and authorization to every endpoint and channel
    subscription.
-   Prevent IDOR by checking participant or group membership on every
    read.
-   Validate and limit message body length.
-   Rate-limit message creation and announcement publication.
-   Prevent blocked users from messaging one another according to
    existing block semantics.
-   Sanitize or safely render message text; do not allow arbitrary HTML.
-   Avoid logging message bodies or sensitive content.
-   Ensure WebSocket subscriptions cannot be guessed or joined by
    non-participants.
-   Protect against notification fan-out abuse.
-   Add moderation/reporting integration if the existing platform
    supports it.
-   Review retention, backups, and deletion behaviour.

## 7. Implementation phases

Each phase must be planned and documented before implementation.
Complete the phase's tests and acceptance criteria before moving to the
next phase. The agent must not silently skip a phase or expand scope.

### Phase 0 --- Repository discovery and technical design

**Goal:** Establish the actual codebase patterns and resolve design
questions before writing code.

Tasks: 1. Inspect the Rails API and React/Vite frontend repositories. 2.
Identify authentication and Account identity patterns. 3. Inspect Group,
group ownership, membership, join/leave/removal, and group visibility
rules. 4. Inspect follow, friendship, block, and moderation models and
policies. 5. Inspect existing notifications, background jobs, push
notifications, and real-time infrastructure. 6. Inspect API routing,
serializers, service objects, policy conventions, and test factories. 7.
Inspect frontend routing, state management, API client, design tokens,
day/night themes, and navigation. 8. Inspect existing unread/read
patterns elsewhere in the product. 9. Check database and deployment
constraints, especially production database and Action Cable adapter.
10. Record decisions, unknowns, risks, and any conflicts with this plan.

Deliverables: - Repository discovery report. - Existing architecture
map. - Proposed model/API/UI design. - Decision log. - Updated phased
implementation plan if repository evidence requires changes.

Acceptance criteria: - Every proposed association maps to a verified
existing model or is clearly identified as new. - Group owner and
membership semantics are confirmed from code. - Notification and
real-time strategies are grounded in current implementation. - No
implementation begins until the design review is complete.

### Phase 1 --- Messaging domain and private-message backend

**Goal:** Build secure, persistent one-to-one text messaging.

Tasks: 1. Add migrations and models for Conversation,
ConversationParticipant, and Message, adapting names to conventions. 2.
Add database constraints and indexes. 3. Implement conversation
creation/find behaviour with duplicate prevention. 4. Implement
participant-scoped conversation access. 5. Implement message creation
with sender derived from authenticated account. 6. Implement message
history pagination and stable ordering. 7. Implement read state and
unread count calculation. 8. Implement message edit/delete rules if
included in the agreed MVP. 9. Add authorization policies and request
validation. 10. Add API serializers and documented response/error
shapes. 11. Add model, service, request, and policy tests. 12. Add rate
limits and safe text handling.

Acceptance criteria: - Only participants can read a private
conversation. - Only a participant can send to that conversation. -
Sender identity cannot be spoofed. - A third account cannot access the
conversation by changing IDs. - Duplicate conversations are prevented
under concurrent requests. - Message history is paginated and ordered
consistently. - Read/unread state is correct for each participant. - No
attachment or media code is introduced.

### Phase 2 --- Private-message frontend and navigation

**Goal:** Deliver a usable one-to-one messaging experience.

Tasks: 1. Add Messages navigation entry and unread badge. 2. Build
inbox/conversation list. 3. Build private conversation view. 4. Build
text-only message composer. 5. Add loading, empty, validation, sending,
failure, and retry states. 6. Add pagination/infinite scroll using
existing frontend patterns. 7. Add participant profile navigation. 8.
Add responsive mobile and desktop layouts. 9. Apply day/night theme
tokens and accessibility requirements. 10. Add frontend tests for core
user flows.

Acceptance criteria: - User can open Messages and see only their own
conversations. - User can start a permitted one-to-one conversation. -
User can send and read text messages. - Unread indicators update
correctly. - UI works at mobile and desktop breakpoints. - No
media/attachment controls are visible or implemented.

### Phase 3 --- Group announcement backend

**Goal:** Allow the current group owner to publish announcements to
group members.

Tasks: 1. Confirm the Group ownership and membership implementation from
Phase 0. 2. Add GroupAnnouncement model and migration, unless a reviewed
alternative is approved. 3. Add indexes and foreign keys. 4. Implement
list, publish, edit, and delete/hide behaviour according to approved
rules. 5. Authorize publishing against the current owner relationship on
every request. 6. Determine eligible recipients from current membership
at publish time. 7. Persist announcement once against the Group. 8.
Integrate notification fan-out using idempotent background jobs and
batching where appropriate. 9. Handle membership changes and job retries
safely. 10. Add audit fields and moderation hooks consistent with
existing patterns. 11. Add model, request, policy, job, and integration
tests.

Acceptance criteria: - A group owner can publish an announcement. - A
non-owner cannot publish, even by calling the API directly. - The
announcement is stored once and linked to the correct Group. - Eligible
members receive in-app notifications without duplicate fan-out. - A
non-member cannot access restricted announcement history. - Members who
join or leave are handled according to the approved membership/history
policy. - No reply endpoint or group chat capability is added.

### Phase 4 --- Group announcement frontend

**Goal:** Give group owners and members a clear announcement experience.

Tasks: 1. Add an announcements area to the appropriate Group screen. 2.
Show Send announcement only to the authorized owner. 3. Add a text-only
announcement composer. 4. Display announcement history with author and
timestamp. 5. Display edited/deleted state where relevant. 6. Add unread
indicators and mark-read behaviour if approved. 7. Add loading, empty,
success, validation, and failure states. 8. Ensure mobile and desktop
layouts follow existing design tokens. 9. Add frontend tests for owner
and member experiences.

Acceptance criteria: - Owner sees the publishing action; ordinary
members do not. - API authorization remains authoritative. - Members can
read announcements they are entitled to access. - Members cannot
reply. - No media controls are present. - Group page remains usable on
mobile and desktop.

### Phase 5 --- Notifications and real-time experience

**Goal:** Make messaging timely and dependable.

Tasks: 1. Complete notification integration for private messages and
group announcements. 2. Add unread badges to navigation and inbox. 3.
Add real-time updates using the verified production-supported mechanism.
4. Add reconnect and stale-connection recovery. 5. Ensure API
refresh/revalidation works if real-time delivery is unavailable. 6. Add
notification preference handling. 7. Add push notifications only if
existing PWA infrastructure supports them safely; otherwise document as
a follow-up. 8. Test job retries, duplicate delivery prevention, and
large group fan-out. 9. Add operational logging and metrics without
logging message bodies.

Acceptance criteria: - New messages and announcements update the UI
promptly when real-time is available. - A reconnect does not duplicate
messages or notifications. - Persistence works independently of
WebSocket availability. - Notification preferences are respected. -
Large group announcements do not cause request timeouts.

### Phase 6 --- Hardening, moderation, accessibility, and release

**Goal:** Prepare the feature for production.

Tasks: 1. Run the complete backend and frontend test suites. 2. Run
linting, formatting, type checks, and security checks used by the
repositories. 3. Review authorization paths and IDOR risks. 4. Test
blocked-user behaviour and group membership changes. 5. Test rate limits
and notification fan-out. 6. Verify privacy, deletion, retention, and
moderation behaviour. 7. Test day/night themes and responsive layouts.
8. Test PWA behaviour and supported browsers. 9. Verify production
environment variables and real-time adapter configuration. 10. Add
feature flag or staged rollout if supported by current architecture. 11.
Prepare release notes, support notes, and rollback procedure. 12.
Monitor errors, job failures, latency, and notification delivery after
release.

Acceptance criteria: - All automated checks pass. - Critical
authorization and privacy tests pass. - No regressions in existing
group, account, notification, or navigation flows. - Production
configuration is documented and verified. - Rollback procedure is
available.

### Phase 7 --- Future enhancement: member group conversations

**Not part of this implementation.**

Potential future capabilities: - Group chat where members can
participate. - Owner/admin moderation and participant management. -
Join/leave system messages. - Group chat notification preferences. -
Member roles and permissions. - Optional replies to announcements or
conversion of an announcement into a discussion.

Do not implement this phase now. The data model should avoid blocking
it, but do not add speculative abstractions that complicate the initial
release.

## 8. Testing strategy

### 8.1 Backend tests

Cover: - Account authentication and sender identity. - Conversation
creation and duplicate prevention. - Participant-only read and write
access. - Non-participant access denial. - Message body validation and
length limits. - Read/unread state per participant. - Edit/delete
permissions and lifecycle. - Group owner-only announcement publishing. -
Non-owner publishing denial. - Current group membership recipient
calculation. - Join/leave/removal behaviour. - Notification idempotency
and retry behaviour. - Rate limiting. - Channel subscription
authorization. - Group visibility and announcement history access.

### 8.2 Frontend tests

Cover: - Inbox loading, empty state, and error state. - Starting a
conversation. - Sending a text message. - Message ordering and
pagination. - Unread indicators. - Owner announcement composer
visibility. - Non-owner absence of publishing controls. - Announcement
history. - No reply UI for announcements. - Responsive layout and theme
states. - Keyboard and accessible control behaviour.

### 8.3 End-to-end scenarios

1.  Account A starts a conversation with Account B.
2.  Account A sends a text message; Account B receives it and sees
    unread state.
3.  Account B opens the conversation; read state updates.
4.  Account C attempts to access the A/B conversation and is denied.
5.  A blocked account attempts to send a message and is denied according
    to block policy.
6.  A group owner publishes an announcement; eligible members receive
    it.
7.  A non-owner attempts to publish an announcement through the API and
    is denied.
8.  A member leaves the group and does not receive subsequent
    announcements.
9.  A new member joins and sees history according to the approved
    policy.
10. A notification job retries without creating duplicate notifications.
11. Real-time delivery is unavailable; users can still retrieve
    persisted messages through the API.

## 9. Documentation plan

Create and maintain documentation in the repository that is the
established home for BVB Hub technical documentation. Confirm the
correct documentation root before creating files.

Suggested structure:

``` text
docs/
  features/
    messaging/
      README.md
      01_product_requirements.md
      02_architecture_and_data_model.md
      03_api_specification.md
      04_authorization_and_privacy.md
      05_notifications_and_realtime.md
      06_frontend_ux_and_accessibility.md
      07_testing_strategy.md
      08_deployment_and_operations.md
      09_decisions_and_open_questions.md
      phases/
        phase_0_repository_discovery.md
        phase_1_private_messaging_backend.md
        phase_2_private_messaging_frontend.md
        phase_3_group_announcement_backend.md
        phase_4_group_announcement_frontend.md
        phase_5_notifications_and_realtime.md
        phase_6_hardening_and_release.md
```

If the project uses a different documentation convention, follow it and
record the mapping rather than creating a competing structure.

### 9.1 Document contents

**README.md** - Feature summary and scope. - Links to all feature
documents. - Current implementation status. - Links to relevant issues
and pull requests.

**01_product_requirements.md** - User stories. - Included and excluded
scope. - Permission rules. - UX behaviour. - Acceptance criteria. -
Product decisions and unresolved questions.

**02_architecture_and_data_model.md** - Domain model and
relationships. - ER diagram. - Data lifecycle. - Indexes and
constraints. - Architectural alternatives considered.

**03_api_specification.md** - Endpoints and HTTP methods. -
Authentication requirements. - Request/response examples. -
Pagination. - Validation and error responses. - Authorization rules per
endpoint.

**04_authorization_and_privacy.md** - Participant access rules. - Group
owner rules. - Membership changes. - Block/report integration. -
Retention and deletion. - Abuse prevention and threat considerations.

**05_notifications_and_realtime.md** - Notification event types. -
Recipient calculation. - Background jobs and retry/idempotency rules. -
Action Cable or selected transport. - Push notification behaviour and
limitations. - Operational failure handling.

**06_frontend_ux_and_accessibility.md** - Routes and navigation. -
Inbox, private conversation, and announcement views. - Component
responsibilities. - Responsive behaviour. - Day/night theme
requirements. - Accessibility requirements. - Explicit confirmation that
media attachments are out of scope.

**07_testing_strategy.md** - Unit, request, policy, job, component, and
end-to-end coverage. - Test data and factories. - Security cases. -
Manual QA checklist.

**08_deployment_and_operations.md** - Required environment/configuration
changes. - Database migration and rollout order. - Background job
requirements. - Real-time adapter requirements. - Monitoring and
troubleshooting. - Rollback steps.

**09_decisions_and_open_questions.md** - Decision log with date,
decision, rationale, and impact. - Unresolved product questions. -
Assumptions that require owner approval.

### 9.2 Phase document template

Each phase document must include: 1. Objective and scope. 2.
Prerequisites and dependencies. 3. Repository files/models/components to
inspect. 4. Detailed implementation tasks. 5. API and data changes. 6.
Authorization and privacy considerations. 7. UI/UX behaviour where
applicable. 8. Tests to add or update. 9. Documentation updates. 10.
Risks and rollback considerations. 11. Acceptance criteria. 12. Explicit
out-of-scope items. 13. Completion checklist and evidence.

Update documentation in the same phase/PR as the implementation. Do not
leave documentation until the end.

## 10. AI development agent prompts

Use the following prompts in order. The agent should work against the
actual repositories and should not invent file paths, models, endpoints,
or existing services.

### Prompt 0 --- Inspect and plan only

``` text
We are planning a text-only messaging feature for BeachVolleyballHub.

The feature has two initial capabilities:
1. One-to-one private text conversations between permitted BVB Hub accounts.
2. Group announcements: the current owner of an existing BVB Hub Group can publish a text announcement visible to eligible group members. Members receive in-app notifications. Members cannot reply to announcements in this implementation.

Explicit exclusions:
- No images, videos, audio, documents, file attachments, uploads, or media controls.
- No member-to-member group chat.
- No voice/video calls.
- Do not implement speculative features outside the approved scope.

Before coding, inspect both the Rails API and React/Vite frontend repositories. Verify:
- Account identity and authentication.
- Group ownership, membership, joining, leaving, removal, and visibility.
- Existing friendship, follow, block, and moderation behaviour.
- Notification models, jobs, preferences, and push infrastructure.
- Action Cable or other real-time configuration, including production adapter.
- API routes, serializers, policies, services, tests, and frontend conventions.
- Navigation, design tokens, day/night themes, and responsive patterns.

Do not assume names or structures. Cite actual repository paths and explain what each relevant component currently does.

Create a discovery report and proposed technical design. Identify conflicts, risks, and unresolved product decisions. Recommend a model and API design, but do not implement anything yet.

Create the documentation structure using the repository's existing documentation convention. Prepare one detailed phase plan per implementation phase.

Stop and report for review before implementation.
```

### Prompt 1 --- Private messaging backend

``` text
Implement Phase 1 only: the backend domain and API for one-to-one private text messaging, following the approved discovery report and phase plan.

Requirements:
- Use the existing Account identity.
- Persist conversations, participants, and text messages.
- Enforce participant-only access on every endpoint.
- Derive sender identity from authentication; never trust client-supplied sender IDs.
- Prevent duplicate one-to-one conversations, including concurrent creation.
- Implement stable message pagination and per-participant read/unread state.
- Apply approved message edit/delete rules.
- Integrate existing block and account eligibility rules.
- Add database constraints, indexes, policies, serializers, and tests according to repository conventions.

Do not add attachments, ActiveStorage associations, uploads, media controls, group chat, or group announcements in this phase.

Update the Phase 1 documentation and API documentation. Run relevant tests, linting, and type/static checks. Report changed files, migration details, test results, and any remaining risks. Do not start Phase 2.
```

### Prompt 2 --- Private messaging frontend

``` text
Implement Phase 2 only: the private one-to-one messaging frontend using the approved API.

Build:
- Messages navigation entry and unread badge.
- Inbox/conversation list.
- Private conversation view.
- Text-only message composer.
- Message history pagination.
- Loading, empty, sending, failure, retry, and validation states.
- Profile navigation and responsive layouts.

Use the existing React/Vite architecture, API client, component conventions, and day/night theme tokens. Do not introduce a new design system.

Do not add image, video, file, camera, gallery, upload, attachment, or group-chat UI.

Add frontend tests for the main user journeys and update the Phase 2 and UX documentation. Run the relevant checks and report results. Do not start Phase 3.
```

### Prompt 3 --- Group announcement backend

``` text
Implement Phase 3 only: group announcement backend.

A group announcement is a text-only item associated with the existing BVB Hub Group. Only the current group owner can publish it. It is visible to eligible group members, who receive in-app notifications. Members cannot reply.

Before coding, re-check the actual group ownership and membership implementation. Enforce ownership on the server for every publish/edit/delete operation. Do not trust a group owner ID or recipient list supplied by the client.

Store each announcement once against the Group. Calculate eligible recipients using the approved membership rules and use the existing notification infrastructure. Make fan-out idempotent and safe for retries and large groups.

Implement migrations, constraints, policies, API endpoints, jobs, tests, and audit behaviour according to the approved plan.

Do not implement member group chat, replies, attachments, images, videos, or media controls.

Update the Phase 3, API, privacy, and notification documentation. Run relevant checks and report results. Do not start Phase 4.
```

### Prompt 4 --- Group announcement frontend

``` text
Implement Phase 4 only: group announcement frontend.

Add an announcements area to the appropriate Group experience, following existing BVB Hub navigation and UI conventions.

The current group owner can see a Send announcement action and publish a text-only announcement. Other members can read announcement history but cannot publish or reply.

Show author, timestamp, edited state where applicable, and loading/empty/success/error states. Use responsive layouts and existing day/night theme tokens.

The UI must not be the security boundary: rely on the API's authorization and handle forbidden responses correctly.

Do not add image/video/file attachments, upload controls, replies, or group chat.

Add frontend tests and update the Phase 4 and UX documentation. Run checks and report results. Do not start Phase 5.
```

### Prompt 5 --- Notifications and real-time

``` text
Implement Phase 5 only: notification and real-time experience.

Inspect the current production-supported notification and real-time infrastructure before making changes.

Complete:
- In-app notifications for private messages and group announcements.
- Unread badge updates.
- Real-time delivery using the verified supported transport.
- Reconnect and stale-connection recovery.
- API refresh/revalidation fallback.
- Existing notification preference integration.
- Idempotent jobs and safe retries.
- Batched group announcement fan-out where appropriate.

A successfully persisted message or announcement must not be lost because push or real-time delivery fails. Do not log message bodies. Do not assume an in-memory adapter is production-safe across multiple processes or instances.

Do not add media or group chat.

Add tests for delivery, retry, duplication, authorization, and fallback. Update the Phase 5 and operations documentation. Run checks and report production configuration requirements. Do not start Phase 6.
```

### Prompt 6 --- Hardening and release

``` text
Implement Phase 6 only: security, privacy, accessibility, regression testing, and release preparation.

Review the complete feature against the approved requirements and all phase documents.

Verify:
- Participant-only private conversation access.
- Current group owner-only announcement publishing.
- Group membership changes and announcement history access.
- Block/report and moderation integration.
- Rate limits and abuse prevention.
- Safe text rendering and body length limits.
- WebSocket/channel authorization.
- Notification idempotency and privacy.
- Deletion, retention, and audit rules.
- Day/night themes, responsive layouts, and accessibility.
- PWA and supported browser behaviour.
- Production job and real-time configuration.
- Migration, staged rollout, monitoring, and rollback.

Run complete backend and frontend test suites, linting, formatting, type/static checks, and available security checks. Fix issues within the approved scope.

Do not add images, videos, attachments, or member group chat.

Update release and operations documentation. Provide a final report with test evidence, migration steps, deployment order, monitoring checklist, known limitations, and rollback instructions.
```

### Prompt 7 --- Documentation audit

``` text
Audit all messaging feature documentation against the implemented code.

Verify that:
- Every documented endpoint, model, association, permission, job, event, and UI route exists and matches the implementation.
- No planned-but-unimplemented feature is described as released.
- The explicit exclusions remain clear: no image/video/file attachments and no member group chat.
- Group announcements are owner-published, stored once against the Group, and visible according to the implemented membership rules.
- Notification and real-time limitations are accurately documented.
- All phase documents, API docs, architecture docs, privacy docs, testing docs, and operations docs link to one another correctly.

Correct inconsistencies and produce a concise documentation audit report. Do not change application behaviour unless a documentation mismatch reveals a genuine defect; report such defects separately.
```

## 11. Delivery and working rules for the AI agent

-   Work in small, reviewable changes.
-   Keep backend and frontend changes aligned, but respect phase
    boundaries.
-   Do not start a later phase until the current phase's acceptance
    criteria and checks pass.
-   Do not overwrite unrelated user changes.
-   Do not create duplicate services or abstractions if an existing
    implementation can be extended safely.
-   Do not invent model names, columns, routes, environment variables,
    or deployment settings.
-   Add migrations that are reversible where practical.
-   Avoid destructive migrations and data loss.
-   Keep secrets and message bodies out of logs.
-   Use existing factories and test conventions.
-   Update docs in the same phase as code.
-   Report commands run and their actual results; never claim a test
    passed if it was not run.
-   If repository evidence conflicts with this plan, stop, explain the
    conflict, and propose a change before proceeding.
-   Do not add image/video attachments or group member chat under any
    circumstance in these phases.

## 12. Final release checklist

### Product

-   [ ] One-to-one private text messaging works.
-   [ ] Group owners can publish text announcements.
-   [ ] Members can read announcements and receive in-app notifications.
-   [ ] Members cannot reply to announcements.
-   [ ] No image/video/file attachment capability exists.

### Security

-   [ ] Private conversation access is participant-scoped.
-   [ ] Group publishing is current-owner-only.
-   [ ] Membership and block rules are enforced server-side.
-   [ ] Rate limiting and safe text rendering are active.
-   [ ] Real-time subscriptions are authorized.

### Quality

-   [ ] Backend tests pass.
-   [ ] Frontend tests pass.
-   [ ] End-to-end scenarios pass.
-   [ ] Lint/type/security checks pass.
-   [ ] Day/night and responsive UI are verified.
-   [ ] No regressions are identified.

### Operations and documentation

-   [ ] Migrations and deployment order are documented.
-   [ ] Background job and real-time configuration are verified.
-   [ ] Monitoring and rollback steps are documented.
-   [ ] All phase and feature documentation is current.
-   [ ] Release notes and known limitations are prepared.

------------------------------------------------------------------------

## 13. Open decisions for product owner

The agent should surface these during Phase 0 rather than silently
deciding them:

1.  **Who can start a private conversation?** Everyone, followed
    accounts, friends, or a configurable preference?
2.  **Can a group owner edit or delete an announcement?** Recommended:
    edit with an edited indicator; deletion subject to an auditable
    rule.
3.  **Can current members see announcements published before they
    joined?** Recommended: yes, while they remain current members,
    unless group privacy rules say otherwise.
4.  **What happens to announcement access after a member leaves?**
    Recommended: access ends if the group itself is private/restricted;
    align with existing group visibility.
5.  **Should group announcements support per-member read receipts?**
    Recommended: start with unread/read state and defer a detailed
    owner-facing recipient list unless there is a clear need.
6.  **Should private-message read receipts be visible to the sender?**
    Recommended: yes, with a future user preference if needed.
7.  **Should group admins/moderators be able to publish announcements?**
    The stated requirement is owner-only. Any broader permission
    requires explicit approval.

## 14. Definition of done

The feature is complete when private one-to-one text conversations and
owner-published group announcements are implemented, secure, tested,
documented, responsive, and deployable; all acceptance criteria pass;
and the explicit exclusions remain out of scope.
