# BeachVolleyballHub — Testing Audit and Implementation Plan

**Document type:** Suggested technical audit and implementation plan  
**Repositories:**
- Frontend: https://github.com/romalopes/beachvolleyballhub_frontend
- API: https://github.com/romalopes/beachvolleyballhub_api

**Primary objective:** Establish a reliable, maintainable testing strategy across the BeachVolleyballHub frontend and API, improve confidence in critical product workflows, introduce repeatable performance testing with Grafana k6, and integrate appropriate checks into CI without requiring an additional paid server.

> **Important:** This is a suggested implementation plan, not a rigid specification. The AI implementation agent must inspect both complete repositories and the current deployed/configured workflows before changing anything. It should identify existing tests, helpers, conventions, duplicated coverage, gaps, and inconsistencies first. It may recommend a different approach when repository evidence supports it. Reuse and improve existing infrastructure wherever practical; do not create parallel frameworks or duplicate documentation unnecessarily.

---

# Part 1 — Goals, scope, principles, and expected outputs

## 1. Goals

The work should:

1. Establish an accurate inventory of existing frontend and API tests.
2. Understand how tests are run locally and in GitHub Actions.
3. Identify missing coverage in high-risk business rules and user journeys.
4. Detect duplicated, obsolete, flaky, slow, or misleading tests.
5. Improve test isolation, determinism, diagnostics, and maintainability.
6. Add targeted unit, component, request/API, integration, and end-to-end tests where they provide distinct value.
7. Add security and privacy regression tests for sensitive account and location data.
8. Introduce Grafana k6 scripts for repeatable API performance checks.
9. Integrate an affordable performance-testing workflow into the existing CI and developer workflow.
10. Document the supported commands, test layers, and maintenance expectations.

The goal is not to maximise the number of tests. The goal is to increase confidence that important behaviour works and remains secure as the product evolves.

## 2. Scope

Inspect both repositories in full, including:

- Application source code and domain/business logic.
- Existing test files, test helpers, fixtures, factories, mocks, and support utilities.
- Dependency manifests and lockfiles.
- Test, coverage, lint, type-check, and build configuration.
- GitHub Actions workflows.
- Database schema, migrations, seeds, and test database configuration.
- Authentication, authorization, and account/profile ownership.
- Background jobs, mailers, scheduled work, and external-service boundaries.
- Frontend routing, state management, API clients, offline/PWA behaviour, and Capacitor-specific code.
- Existing developer and testing documentation.
- Docker, deployment, and environment configuration where relevant to safe testing.

Do not assume the repository structure, commands, dependencies, or current implementation still match earlier descriptions. Verify them directly.

## 3. Core principles

### 3.1 Audit before implementation

Do not start by installing a new testing framework or creating large numbers of tests.

First map the existing setup and establish a baseline. Explain what is already covered, what is duplicated, what is missing, and why proposed changes are necessary.

### 3.2 Reuse before replacing

Prefer existing frameworks and established project conventions. Add a new dependency only when there is a clear gap that cannot be addressed cleanly with the current stack.

### 3.3 Test behaviour, not implementation details

Tests should protect observable behaviour and business rules. Avoid brittle tests that fail whenever internal component structure, CSS classes, or private method names change.

### 3.4 Prioritise risk

Prioritise authentication, authorization, ownership, privacy, financial/subscription behaviour, assessment and ranking rules, and core user journeys over low-impact presentation details.

### 3.5 Keep tests deterministic

Tests must not depend on live third-party APIs, real email delivery, uncontrolled time, random data, external network availability, or execution order. Use explicit fakes, stubs, factories, and controlled clocks where appropriate.

### 3.6 Avoid unnecessary infrastructure cost

Do not propose a separate paid server just to run tests or k6. Run ordinary tests in the existing local and GitHub Actions workflows. Run k6 locally, in CI, or against an approved existing non-production environment. Grafana Cloud is optional, not a requirement.

## 4. Expected deliverables

At the end of the work, provide:

- A repository-by-repository testing audit.
- A list of existing test commands and CI jobs, verified against the repositories.
- A test coverage and risk-gap matrix.
- A duplication/flakiness/maintenance report.
- A prioritised implementation plan with rationale.
- Implemented tests and configuration changes, where approved by the audit.
- k6 scripts and instructions.
- CI changes, if justified.
- Updated testing documentation.
- A final report listing changes, commands executed, results, remaining gaps, and recommendations.

## 5. Product areas to consider during the audit

These are known BeachVolleyballHub product concepts. Confirm their current implementation and naming before writing tests.

- Accounts and authentication.
- Player and coach profiles, both associated directly with an account; there is no separate `Person` model in the intended domain design.
- Account identity and PlayerProfile/CoachProfile linking or merging.
- Roles and permissions, including Admin, Curator, and Coach.
- Coach invitations and limits on which profiles a coach may manage.
- Public profiles and profile media.
- Friends, followers, silencing, blocking, and notification behaviour.
- User locations, including origin, base, and current location, and location privacy.
- Organisations, teams, and membership.
- Tournaments and tournament participation.
- Training activities, schedules, and calendar views.
- Drills and training plans.
- Assessment sessions, ranking consolidation, and skill-level calculation.
- Analysis requests and their assignment/status workflow.
- Subscription tiers and feature access.
- Weather information and volleyball suitability advice.
- Offline/PWA behaviour and Capacitor compatibility.
- Notifications, email, background jobs, and file/media handling.

Do not assume every item is already implemented. Mark each as implemented, partial, planned, or not found.

---

# Part 2 — Suggested testing architecture and risk model

## 6. Suggested test layers

Use the smallest test layer that can provide meaningful confidence. The following is a target model, not a requirement to create every category if the existing architecture already provides equivalent coverage.

| Layer | Main purpose | Typical examples |
|---|---|---|
| Unit | Isolated business logic | scoring, calculations, policies, utility functions |
| Model/domain | Validations and domain behaviour | associations, constraints, lifecycle rules |
| Request/API | HTTP contract and authorization | status codes, payloads, access control |
| Component | User-visible component behaviour | forms, dialogs, filters, navigation |
| Frontend integration | Multiple frontend modules working together | API client + state + page |
| System/E2E | Critical full user journeys | sign-in, create/edit workflows, assessment |
| Performance | Throughput, latency, and stability | representative API workloads |
| Security/privacy | Prevent access and data leaks | ownership, private location, role boundaries |

Avoid testing the same behaviour at every layer without a reason. For example, a calculation may have detailed unit tests and a small number of request-level tests proving that the API exposes the result correctly.

## 7. Risk-based prioritisation

Classify test gaps by:

- **Critical:** security, privacy, account access, data corruption, incorrect ranking/skill outcomes, payment/subscription entitlement errors.
- **High:** core workflows such as profiles, assessments, tournaments, training, social connections, and analysis requests.
- **Medium:** filtering, sorting, secondary settings, and non-critical notifications.
- **Low:** purely cosmetic details that do not affect accessibility or usability.

For each gap, record:

1. User or business impact.
2. Likelihood of regression.
3. Existing coverage.
4. Most appropriate test layer.
5. Estimated implementation effort.
6. Dependencies or risks.

## 8. Test design expectations

- Assert meaningful outcomes rather than incidental implementation details.
- Cover valid, invalid, boundary, and unauthorized cases.
- Include regression tests for every confirmed bug fixed during this work.
- Prefer factories/builders over large, opaque fixtures where the current project supports them.
- Keep test data explicit and readable.
- Ensure tests clean up created records and temporary files.
- Do not make tests order-dependent.
- Do not use production credentials, production data, or real customer records.
- Do not weaken application validations or authorization merely to make tests pass.

---

# Part 3 — Phase 0: complete repository audit and baseline

## 9. Phase 0 is mandatory

Before implementing new tests, inspect both repositories and produce an audit. Do not infer the current state from old documentation or previous estimates.

### 9.1 Frontend audit

Inspect:

- `package.json` and lockfile.
- Vite configuration.
- Vitest configuration and setup files.
- React Testing Library usage.
- Coverage provider and thresholds.
- TypeScript configuration and type-check command.
- ESLint and formatting configuration.
- Existing test directory conventions.
- API client and request mocking strategy.
- Router and state-management test patterns.
- IndexedDB, service worker, PWA, and Capacitor test support.
- Existing E2E tooling, if any.
- Frontend GitHub Actions workflows.

Identify:
- Number and location of test files.
- Test files that contain no meaningful assertions.
- Duplicated tests.
- Tests relying on implementation details.
- Untested critical components/pages.
- Flaky tests, skipped tests, and broad mocks.
- Whether coverage thresholds are enforced in CI.

### 9.2 API audit

Inspect:

- `Gemfile` and lockfile.
- Rails and Ruby versions.
- Minitest/RSpec configuration (verify which is actually used).
- SimpleCov or other coverage configuration.
- `test/` or `spec/` structure.
- Factories, fixtures, helpers, and support modules.
- Request, model, service, job, mailer, and system tests.
- Database test configuration.
- External service adapters and test doubles.
- Authentication and authorization implementation.
- Background job adapter and test mode.
- Active Storage test configuration.
- API documentation and existing testing guides.
- API GitHub Actions workflows.

Identify:
- Number and location of test files.
- Untested controllers/endpoints and domain services.
- Tests that overlap or duplicate coverage.
- Tests that depend on execution order or external systems.
- Missing authorization and ownership cases.
- Existing system-test coverage and runtime.
- Whether coverage is collected and enforced.

### 9.3 CI and developer workflow audit

For both repositories, document:

- Workflow names and triggers.
- Runtime versions and dependency caching.
- Database/services started by CI.
- Commands actually executed.
- Test parallelisation.
- Coverage artifact handling.
- Lint/type-check/build/security checks.
- Whether failures block merging.
- Whether test results are visible and actionable.

Verify the commands from a clean checkout where practical. Do not copy commands from old documentation without testing them.

### 9.4 Baseline

Run the existing supported commands before changing configuration.

Capture:
- Pass/fail result.
- Duration.
- Number of tests/examples.
- Skipped/pending count.
- Coverage report, if available.
- Warnings and deprecations.
- Known flaky failures.
- Build, lint, and type-check results.

Do not hide pre-existing failures. Separate baseline failures from regressions introduced by the implementation.

### 9.5 Audit report

Create or update a single canonical document, preferably under an existing documentation convention. If there is no suitable location, consider:

- `docs/testing/TESTING_AUDIT.md`
- `docs/testing/TESTING_STRATEGY.md`
- `docs/testing/IMPLEMENTATION_ROADMAP.md`

Do not create duplicate documents if equivalent material already exists. Link to and consolidate existing documentation where possible.

The report should include a file/path inventory, test commands, CI map, coverage summary, risk matrix, duplication findings, and recommendations.

### 9.6 AI agent prompt — Phase 0

> Inspect the complete BeachVolleyballHub frontend and API repositories before changing code. Audit all existing tests, test helpers, factories, fixtures, mocks, coverage configuration, scripts, dependencies, documentation, and GitHub Actions workflows. Verify current commands and run the existing baseline where possible.
>
> Do not add a framework or create new tests yet. Identify what is already tested, what is duplicated, what is obsolete or flaky, and which important business rules and user journeys lack meaningful coverage. Map each gap to the appropriate test layer and explain the risk.
>
> Produce a concise but detailed audit report with evidence: paths, configuration references, commands, and observed results. Distinguish verified facts from assumptions. Reconcile the report with existing documentation rather than creating duplicate guidance. Finish with a prioritised implementation proposal and wait for review before making broad structural changes.

---

# Part 4 — Phase 1: API testing foundation and domain coverage

## 10. Phase 1 objectives

After the audit is reviewed, improve the API test foundation only where needed.

Potential areas include:

- Reliable database setup and cleanup.
- SimpleCov configuration and meaningful coverage reporting.
- Consistent factory/fixture usage.
- Shared test helpers for authentication and common request setup.
- Stable background job and mailer tests.
- External service isolation.
- Clear separation between unit, request, and system tests.

Do not replace Minitest with RSpec, or vice versa, unless the audit demonstrates a compelling reason and the migration is explicitly approved.

## 11. Coverage configuration

If SimpleCov is already present, inspect and improve its existing setup rather than adding a second coverage tool.

Possible improvements:

- Start coverage before application code is loaded.
- Exclude generated code and irrelevant files transparently.
- Group files by meaningful application area.
- Track line and branch coverage where supported.
- Generate machine-readable output for CI when useful.
- Ensure coverage is not accidentally overwritten by parallel test processes.
- Establish thresholds only after the baseline is understood.

Avoid setting an arbitrary high global threshold that encourages low-value tests. Prefer incremental thresholds and stronger expectations for critical domain code.

## 12. API test categories

### 12.1 Models and domain rules

Test:
- Valid and invalid records.
- Required fields and uniqueness.
- Important associations and ownership.
- State transitions.
- Domain invariants.
- Boundary conditions.
- Destruction/dependency behaviour where relevant.

### 12.2 Services and business logic

Test services independently where they contain meaningful business rules. Keep tests focused and avoid reproducing the implementation line by line.

Examples to verify against the codebase:
- Assessment scoring and consolidation.
- Skill-level calculation.
- Weather suitability scoring and labels.
- Profile merge behaviour.
- Location radius/geospatial calculations.
- Subscription entitlement checks.
- Analysis request transitions.

### 12.3 Request/API tests

For important endpoints, cover:

- Successful request and response shape.
- Authentication required or optional as intended.
- Authorization by role.
- Record ownership.
- Invalid parameters and validation errors.
- Missing records.
- Pagination, filtering, and sorting where applicable.
- Consistent error response format.
- Protection against mass assignment and parameter tampering.

### 12.4 Jobs, mailers, and integrations

- Assert that jobs are enqueued with the expected arguments.
- Test job behaviour with controlled dependencies.
- Test mailer recipients, subjects, and relevant content.
- Stub external HTTP/API boundaries.
- Never deliver real email or call live third-party services from ordinary tests.
- Verify retries and failure handling only where those behaviours are part of the application contract.

### 12.5 Active Storage and media

Where media handling exists, test:
- Accepted and rejected file types.
- Size limits.
- Attachment ownership.
- Replacement and deletion behaviour.
- Authorization to view or download protected media.
- Safe handling of missing attachments.

## 13. API test quality requirements

- Use the project's actual test framework and conventions.
- Avoid excessive global setup.
- Prefer explicit test names that describe behaviour.
- Keep test setup smaller than the behaviour being tested.
- Avoid relying on database IDs or record creation order.
- Use transactional tests or the established cleanup strategy.
- Make tests safe to run in parallel if the project supports parallel execution.
- Ensure test environment configuration cannot point to production services.

### AI agent prompt — API foundation

> Based on the approved audit, improve the API testing foundation using the existing Rails test framework and repository conventions. Inspect the current SimpleCov, fixtures/factories, helpers, database cleanup, job, mailer, and external-service setup before modifying them.
>
> Make only changes justified by identified problems. Add or improve tests for high-risk domain rules and API contracts, especially authentication, role permissions, ownership, validation, and state transitions. Keep third-party services isolated and tests deterministic.
>
> Do not introduce a second test framework or duplicate existing coverage. Run the relevant tests after each logical change, then run the full API test suite and report the exact commands, results, coverage changes, and remaining gaps.

---

# Part 5 — Phase 2: critical BeachVolleyballHub domain workflows

## 14. Account, identity, and profile rules

Verify the current domain design before writing tests. The intended model has an Account associated directly with PlayerProfile and CoachProfile; do not introduce or assume a separate Person model.

Test relevant behaviour such as:

- Account can have the permitted profile combinations.
- Profile ownership is enforced.
- A user cannot access or modify another user's private account data.
- Player and coach profile linking/merging is restricted to the same account where required.
- Merge operations preserve the correct data and relationships.
- Duplicate or conflicting merges are handled safely.
- Profile creation, editing, and deletion follow the intended lifecycle.
- Public profile fields are separated from private account fields.

## 15. Roles, permissions, and coach invitations

Test:
- Admin and Curator capabilities.
- Coach capabilities and restrictions.
- Ordinary player permissions.
- Unauthorized role escalation attempts.
- Coach invitations and acceptance/decline flows.
- A coach can only manage profiles they are permitted to manage.
- Invitation expiry, duplicate invitations, and invalid tokens where implemented.
- Authorization is enforced by the API, not only by hiding frontend controls.

## 16. Assessment and ranking consolidation

This is a high-priority domain area because incorrect results can undermine user trust.

Verify the actual implementation and intended business rules. Test:
- Assessment session creation and eligibility.
- Coach permissions to assess eligible players.
- Validation of assessment inputs and score ranges.
- Assessment completion and status transitions.
- Consolidation behaviour when multiple eligible assessment sessions exist.
- Selection rules when a team or group needs to choose among available results.
- Prevention of unauthorized assessment changes.
- Handling of missing, incomplete, stale, or conflicting data.
- Recalculation and persistence behaviour.
- Correct handling of rounding and boundary values.

## 17. Official skill-level calculation

The known intended skill labels are:

`B`, `BB`, `BBB`, `A`, `AA`, `AAA`, `AAAA`

The intended calculation may use an eligible AssessmentSession or a Ranking Consolidation average. Confirm the current source of truth in the repository and product rules before testing.

Tests should verify:
- Each level boundary.
- Values just below, at, and above each boundary.
- Rounding behaviour.
- Missing assessment data.
- Multiple assessments.
- Consolidated results.
- Eligibility rules.
- Whether the result is official or self-reported.
- Correct visibility and update behaviour.

Do not duplicate calculation logic in test helpers. Use known input/output examples and assert the public behaviour.

## 18. User locations and privacy

Test:
- Origin, base, and current location semantics as currently implemented.
- Manual current-location changes, if that is the product rule.
- Geolocation permission handling on the frontend.
- Privacy levels and visibility rules.
- Private locations are never exposed to unauthorized users.
- Public profile responses omit restricted location detail.
- Location ownership and update permissions.
- Geospatial/radius queries, including boundary cases.
- Invalid or incomplete coordinates.
- No private location is passed to maps or public API responses without authorization.

## 19. Social connections

Where implemented, test:
- Friend request creation and acceptance.
- Duplicate requests.
- Decline and resend restrictions.
- Follow/unfollow behaviour independent of friendship.
- Silencing and blocking.
- Blocked accounts cannot perform prohibited interactions.
- Follower visibility and notification preferences.
- Authorization and privacy on all relationship endpoints.

## 20. Other critical workflows

Add tests for implemented functionality in:
- Tournaments and participation.
- Permanent and temporary teams/partnerships.
- Training activities and calendar data.
- Drill management and training plans.
- Analysis request assignment and statuses.
- Subscription tiers and feature access.
- Weather scoring and advice labels.
- Notifications and background processing.

Keep planned/deferred product features out of the test suite until they exist. Do not create tests that force implementation of features that have not been approved.

### AI agent prompt — domain coverage

> Inspect the current implementation and product rules for accounts, profiles, permissions, assessments, ranking consolidation, skill-level calculation, locations, social connections, tournaments, training, subscriptions, weather, and analysis workflows.
>
> Confirm which features are implemented and identify the actual source of truth for each rule. Add regression tests for high-risk behaviour and boundary conditions. Pay particular attention to account ownership, role enforcement, private data exposure, assessment eligibility, ranking calculations, and skill-level thresholds.
>
> Do not invent business rules or test deferred features. Where requirements are ambiguous or implementation conflicts with existing documentation, document the inconsistency and recommend a resolution instead of silently choosing one.

---

# Part 6 — Phase 3: frontend testing foundation and functional coverage

## 21. Frontend foundation

The known frontend stack has included React, TypeScript, Vite, Vitest, React Testing Library, V8 coverage, and jsdom. Verify current dependencies and configuration before making changes.

Review:
- Vitest setup and environment.
- React Testing Library patterns.
- User-event simulation.
- Mock Service Worker or the existing API mocking approach.
- Coverage configuration and thresholds.
- TypeScript type checking.
- ESLint.
- Fake IndexedDB setup.
- Router and provider test helpers.
- PWA/service worker test strategy.
- Capacitor-specific behaviour.

Do not add a second browser or component test framework if an equivalent one already exists.

## 22. Component and page testing

Prioritise user-visible behaviour:

- Forms: validation, submission, disabled/loading state, and error display.
- Dialogs and menus: opening, closing, keyboard interaction, and focus behaviour.
- Lists: loading, empty, error, filtering, and pagination states.
- Profile pages: public/private field visibility and editing permissions.
- Assessment forms and result presentation.
- Tournament and training workflows.
- Calendar event display and interactions.
- Social connection actions.
- Subscription and feature access states.
- Weather information and suitability display.
- Analysis request forms and status presentation.

Use accessible roles and labels in queries where possible. Avoid brittle selectors tied to styling or component implementation.

## 23. API client and state testing

Test:
- Correct request methods, paths, and payloads.
- Authentication headers and token handling.
- Error and expired-session handling.
- Loading and retry behaviour where implemented.
- Pagination and query parameter handling.
- Consistent parsing of API responses.
- Cancellation/race handling where relevant.
- Cache invalidation and stale data behaviour.

Mock network boundaries rather than mocking every internal module. Use the project's existing convention.

## 24. Accessibility and responsive behaviour

Add targeted checks for:
- Accessible names and labels.
- Keyboard navigation.
- Focus management in dialogs.
- Form error association.
- Semantic headings and landmarks.
- Contrast where automated tooling can reliably assess it.
- Responsive navigation and essential workflows at supported viewport sizes.

Automated accessibility checks are useful but do not replace manual keyboard and screen-reader review.

## 25. Offline and PWA behaviour

Verify actual product requirements before adding tests. Potential cases:
- App shell availability.
- Cached assets and icons.
- API cache policy.
- Weather cache policy.
- Offline fallback and recovery.
- IndexedDB persistence.
- Data synchronisation after reconnecting.
- Stale data indication.
- Cache version updates.
- Logout and account-switch cache isolation.

Ensure private user data is not accidentally shared across accounts through persistent caches.

## 26. Coverage thresholds

Review existing thresholds before changing them. Earlier inventory notes suggested frontend thresholds around:

- Statements: 65%
- Branches: 58%
- Functions: 60%
- Lines: 68%

These figures are preliminary and must be verified against the current repository configuration. Do not assume they remain current.

If thresholds exist:
- Confirm CI enforces them.
- Identify excluded files and whether exclusions are justified.
- Avoid reducing thresholds merely to make CI green.
- Increase thresholds incrementally after meaningful tests are added.
- Prioritise critical business logic over a blanket percentage target.

### AI agent prompt — frontend

> Audit the frontend test setup and all existing tests before adding coverage. Verify package scripts, Vitest configuration, coverage thresholds, React Testing Library conventions, API mocking, IndexedDB support, PWA behaviour, and CI workflows.
>
> Identify duplicated, brittle, skipped, or low-value tests. Then add focused tests for important user-visible behaviour and API integration. Prioritise forms, permissions, profile visibility, assessments, ranking display, locations, social connections, training, tournaments, calendar, subscriptions, and offline/account isolation where those features exist.
>
> Use accessible queries and realistic user interactions. Do not over-mock internal implementation. Reuse existing helpers and conventions. Run tests, coverage, type checking, lint, and build; report exact results and remaining gaps.

---

# Part 7 — Phase 4: integration and end-to-end testing

## 27. Purpose

Integration and E2E tests should cover a small set of complete, high-value user journeys that cannot be adequately verified by unit or component tests alone.

They should not become a slow duplicate of the entire test suite.

## 28. Audit existing E2E capability first

The earlier repository inventory did not identify a dedicated Playwright or Cypress setup, but this is only a preliminary observation. Verify the current repositories.

The API has previously used Rails system tests with Capybara/Selenium. Confirm whether these remain active and what they cover.

If an existing E2E tool is sufficient, retain it. If there is no adequate browser-level approach, compare options before adding one.

Possible considerations:
- Playwright: cross-browser support and modern browser automation.
- Cypress: existing team familiarity and current project integration.
- Rails system tests: useful for server-rendered/system-level API application behaviour where applicable.

Do not add Playwright and Cypress together without a compelling, documented reason.

## 29. Suggested critical journeys

Choose journeys based on actual implemented functionality and the current product architecture.

Examples:

1. User signs in and views their own dashboard.
2. User edits their profile and verifies the public profile presentation.
3. Coach accesses an eligible player profile and performs an assessment.
4. Assessment result is consolidated and the correct skill level is displayed.
5. User creates or updates a tournament/training activity where permitted.
6. User creates a friend request or follows another account.
7. User changes location settings and verifies privacy.
8. User submits an analysis request and sees its status.
9. User accesses a subscription-restricted feature and receives the expected result.
10. User reloads or reconnects after offline use, where supported.

Keep each E2E flow independent and use dedicated test accounts/data.

## 30. Test environment

- Use a dedicated test database and test credentials.
- Stub external APIs and email.
- Avoid production data.
- Ensure cleanup between runs.
- Use deterministic dates and seeded data.
- Capture useful screenshots, traces, or logs on failure if supported.
- Avoid arbitrary sleeps; wait for observable application states.
- Keep the smoke suite short enough for routine CI.

## 31. CI strategy

A practical structure may be:

- Pull request: unit, component, request/API, lint, type check, build, and a small E2E smoke suite.
- Main branch: full relevant suite and broader E2E coverage.
- Scheduled workflow: slower or more comprehensive checks, if justified.

Use existing workflow conventions and avoid running the same expensive suite redundantly.

### AI agent prompt — integration/E2E

> Inspect all existing browser/system/integration testing before selecting or adding tooling. Determine whether Rails system tests or an existing frontend E2E framework already covers the required journeys.
>
> Propose the smallest useful E2E suite for critical workflows. Add tests only for behaviour that benefits from end-to-end verification. Use isolated test data, controlled external services, reliable waits, and cleanup. Do not add both Playwright and Cypress unless there is a specific justified need.
>
> Integrate the suite into existing CI in a cost-conscious way. Report runtime, reliability, test coverage, and any environment requirements.

---

# Part 8 — Phase 5: security, privacy, and CI quality gates

## 32. Security and privacy regression testing

Security checks should focus on actual application risks and enforce server-side behaviour.

### 32.1 Authentication and authorization

Test:
- Unauthenticated access to protected endpoints.
- Role-based access.
- Ownership checks.
- Attempts to change another account's records.
- Attempts to escalate roles or permissions.
- Invalid, expired, or revoked authentication credentials.
- Correct handling of public versus private resources.

### 32.2 Privacy

Test:
- Private location data is not exposed in public responses.
- Private profile/account fields are not leaked.
- Restricted media cannot be downloaded by unauthorized users.
- Blocked relationships enforce the intended restrictions.
- Cached private data is not exposed after logout or account switching.
- API serializers only expose intended fields.

### 32.3 Input and upload handling

Test:
- Strong parameter restrictions.
- Validation of identifiers and query parameters.
- File type and size validation.
- Unsafe or unexpected input.
- Error responses do not disclose secrets or internal stack traces.

### 32.4 Rate limiting and abuse protection

Where Rack Attack or equivalent controls exist, test:
- Intended limits.
- Correct response when a limit is exceeded.
- Appropriate keying by user/IP.
- Safe behaviour for authenticated and unauthenticated routes.
- Test isolation so limits do not leak between test cases.

## 33. CI quality gates

Review the current GitHub Actions workflows before editing them.

A sensible quality gate may include:

**Frontend**
- Install using the repository's lockfile and package manager.
- Lint.
- Type check.
- Unit/component tests.
- Coverage threshold.
- Production build.
- Small E2E smoke suite where reliable.

**API**
- Install dependencies.
- Prepare test database.
- Run unit/model/request tests.
- Run system tests where appropriate.
- Coverage report/threshold.
- Security checks already used by the project.

Do not duplicate checks that already run in another workflow. Preserve existing security scanning unless the audit finds a clear issue.

## 34. CI reliability and cost

- Cache dependencies using supported GitHub Actions mechanisms.
- Use explicit runtime versions.
- Avoid unnecessary service containers.
- Parallelise only when tests are safe and the runtime improvement is meaningful.
- Upload test/coverage artifacts when useful for diagnosis.
- Use concurrency cancellation for superseded pull-request runs if appropriate.
- Keep secrets out of logs.
- Do not expose production credentials to pull-request workflows.
- Do not make CI depend on a paid external performance service.

---

# Part 9 — Phase 6: Grafana k6 performance testing

## 35. Why k6

Grafana k6 is a scriptable load-testing tool suitable for repeatable API performance checks. It can run locally or in CI and does not require a dedicated server.

Use k6 to answer practical questions:

- Does the API respond reliably under expected traffic?
- Which endpoints have higher latency?
- Does error rate increase under load?
- Does performance degrade as concurrent users increase?
- Are there regressions between builds?

k6 complements functional tests. It does not replace them.

## 36. Cost-conscious operating model

The recommended initial setup is:

1. Install k6 locally for developer use.
2. Store scripts in the API repository, unless the audit recommends a shared location.
3. Run a small smoke test against local development/test infrastructure.
4. Run a modest performance check in CI against an isolated local test stack only if it is reliable and affordable.
5. Optionally run scheduled tests against an approved staging/non-production environment.
6. Store summaries as CI artifacts.
7. Add Grafana Cloud or another hosted dashboard only if a real monitoring need emerges.

Do not purchase Grafana Cloud merely to start using k6. Local CLI execution is sufficient for the initial phase.

## 37. Where to store k6 scripts

If the API repository has no established performance-test directory, consider:

```text
performance/
  k6/
    README.md
    config/
      thresholds.js
    scenarios/
      smoke.js
      api-load.js
      api-stress.js
      api-spike.js
      api-soak.js
    helpers/
      auth.js
      data.js
```

Adapt this to the repository's existing structure. Avoid creating a second performance-test directory if one already exists.

## 38. Installation

### macOS with Homebrew

```bash
brew install k6
```

### Verify

```bash
k6 version
```

Use the official k6 installation instructions if the operating system or package manager differs.

## 39. Environment configuration

Use environment variables rather than hardcoding URLs, tokens, or credentials.

Example:

```bash
export K6_BASE_URL="http://localhost:3000"
export K6_AUTH_TOKEN="your-test-token"
```

For a non-production target:

```bash
export K6_BASE_URL="https://your-approved-staging-api.example"
```

The example hostname is a placeholder. Use the real approved environment value.

Rules:
- Never commit tokens or passwords.
- Do not use real customer accounts.
- Do not run load tests against production unless there is explicit approval and a controlled plan.
- Use dedicated test accounts and test data.
- Ensure test data can be safely cleaned up.
- Keep secrets masked in CI logs.
- Match the actual authentication scheme. Do not assume every endpoint uses bearer tokens.

## 40. Example smoke test

Create `performance/k6/scenarios/smoke.js` or adapt the existing location:

```javascript
import http from 'k6/http';
import { check, sleep } from 'k6';

const BASE_URL = __ENV.K6_BASE_URL || 'http://localhost:3000';

export const options = {
  vus: 1,
  iterations: 5,
  thresholds: {
    http_req_failed: ['rate<0.01'],
    http_req_duration: ['p(95)<1000'],
  },
};

export default function () {
  const response = http.get(`${BASE_URL}/up`);

  check(response, {
    'health endpoint returns success': (r) => r.status === 200,
  });

  sleep(1);
}
```

The `/up` path is an example Rails health endpoint. Confirm the actual route and whether it is suitable for testing. If unavailable, select a safe, lightweight endpoint that exists.

Run:

```bash
K6_BASE_URL="http://localhost:3000" k6 run performance/k6/scenarios/smoke.js
```

## 41. Example API load test

The following is illustrative. Replace the paths and authentication handling with endpoints verified in the repository. Use read-only endpoints initially.

```javascript
import http from 'k6/http';
import { check, sleep } from 'k6';

const BASE_URL = __ENV.K6_BASE_URL || 'http://localhost:3000';
const TOKEN = __ENV.K6_AUTH_TOKEN || '';

const ENDPOINTS = [
  '/up',
  // Add verified, safe, representative GET endpoints here.
];

export const options = {
  stages: [
    { duration: '1m', target: 5 },
    { duration: '3m', target: 10 },
    { duration: '1m', target: 0 },
  ],
  thresholds: {
    http_req_failed: ['rate<0.01'],
    http_req_duration: ['p(95)<1000', 'p(99)<2000'],
  },
};

export default function () {
  const path = ENDPOINTS[__ITER % ENDPOINTS.length];

  const headers = TOKEN
    ? { Authorization: `Bearer ${TOKEN}` }
    : {};

  const response = http.get(`${BASE_URL}${path}`, { headers });

  check(response, {
    'response is successful': (r) => r.status >= 200 && r.status < 400,
  });

  sleep(1);
}
```

Important:
- This example assumes bearer-token authentication when a token is provided. Adapt it to the application's real authentication.
- Do not add endpoints until their method, access requirements, and side effects are understood.
- A request returning `401` or `403` may mean the test setup is wrong, not that the server is slow.
- Use realistic test accounts and data.
- Avoid endpoints that create records until cleanup and idempotency are designed.

Run:

```bash
K6_BASE_URL="http://localhost:3000" \
K6_AUTH_TOKEN="your-test-token" \
k6 run performance/k6/scenarios/api-load.js
```

## 42. Performance test types

| Test | Purpose | Initial use |
|---|---|---|
| Smoke | Verify scripts and target are functioning | Every script change |
| Load | Model expected normal traffic | Baseline and scheduled |
| Stress | Increase load to find degradation | Controlled, non-production |
| Spike | Sudden traffic increase | Later, when useful |
| Soak | Sustained load to reveal slow degradation | Later, scheduled |

Do not begin with aggressive stress, spike, or soak tests. Start with a low-volume smoke test and a modest load profile.

## 43. Suggested initial thresholds

Example thresholds such as:

- Request failure rate below 1%.
- 95th percentile response time below 1 second.
- 99th percentile response time below 2 seconds.

These are starting examples, not confirmed service-level objectives. Establish realistic thresholds from baseline measurements, endpoint type, target environment, and product requirements.

Do not apply one latency threshold blindly to every endpoint. Document exceptions and why they exist.

## 44. Test data and workload design

Build workloads around representative, safe operations:
- Health/readiness check.
- Public read-only data.
- Authenticated read-only profile or list endpoints.
- Search/filter requests.
- Other frequently used read endpoints.

Only add write workloads when:
- The endpoint's side effects are understood.
- Test records are isolated.
- Cleanup is reliable.
- Duplicate requests cannot damage data.
- The target is non-production and approved.

Use a realistic mix of requests rather than repeatedly hitting a single endpoint unless that is the specific test objective.

## 45. Running k6

Examples:

```bash
# Smoke
k6 run performance/k6/scenarios/smoke.js

# Load
k6 run performance/k6/scenarios/api-load.js

# JSON output for later analysis
k6 run --out json=performance-results.json \
  performance/k6/scenarios/api-load.js
```

Keep generated result files out of source control unless there is a deliberate reason to retain a small baseline artifact. Prefer CI artifacts for run-specific output.

## 46. CI integration

Start with a manual or scheduled workflow rather than running a load test on every pull request.

A reasonable progression:

1. Developer runs smoke test locally.
2. CI runs a very small smoke test against a local ephemeral API stack, if practical.
3. Scheduled workflow runs a modest load test against an approved non-production target.
4. Results are stored as workflow artifacts.
5. Only after stable baselines exist should performance regression thresholds become merge-blocking.

Do not let performance tests create unexpected traffic or costs. Set maximum virtual users, duration, and request rate deliberately.

## 47. Results and monitoring

For each run, record:
- Commit SHA.
- Date/time.
- Target environment.
- k6 version.
- Scenario name.
- Virtual users and duration.
- Request count.
- Error rate.
- p50, p90, p95, and p99 latency.
- Any threshold failures.
- Relevant application logs/metrics, where available.

A k6 result alone does not identify the bottleneck. Correlate it with application and database metrics before making optimisation decisions.

### AI agent prompt — k6

> Inspect the API repository and current deployment/testing setup. Determine whether k6 or another performance-testing tool already exists. If no suitable setup exists, propose a minimal k6 structure that can run locally and optionally in GitHub Actions without requiring a paid server or Grafana Cloud account.
>
> Identify safe, representative endpoints and the actual authentication scheme. Start with read-only smoke/load scenarios. Do not invent routes, assume bearer authentication, create uncontrolled data, or target production. Add environment-variable configuration, documented thresholds based on a measured baseline, and clear safety limits.
>
> Provide commands for macOS/local use and CI. Ensure secrets are never committed or printed. Explain how results should be interpreted and how to add scenarios safely.

---

# Part 10 — Phase 7: monitoring, rollout, documentation, and final acceptance

## 48. Performance diagnosis

When k6 identifies a regression, investigate systematically:

1. Confirm the result is repeatable.
2. Compare the same scenario, environment, and commit baseline.
3. Identify the slow endpoints and response percentiles.
4. Review application logs and error rates.
5. Inspect database query duration and query count.
6. Look for N+1 queries and missing indexes.
7. Inspect external service calls and timeouts.
8. Review memory and CPU pressure.
9. Check background job activity and web-process contention.
10. Make one targeted change at a time and rerun the same test.

Do not optimise based only on a single noisy run.

## 49. Application observability

Review existing monitoring before adding tools. If Sentry, OpenTelemetry, or other instrumentation is already present, understand what it captures and how it is configured.

Potential useful signals:
- Request rate.
- Error rate.
- Response latency.
- Database query latency.
- Job queue depth and job duration.
- Memory and CPU usage.
- External service latency and failures.

Avoid adding a complex observability stack merely to complete this testing project. Prefer existing tools and lightweight improvements.

## 50. Rollout plan

Suggested sequence:

### Phase 0 — Audit and baseline
- Inspect both complete repositories.
- Map tests, dependencies, CI, and documentation.
- Run existing baseline.
- Deliver audit and prioritised proposal.

### Phase 1 — API foundation
- Improve test reliability and coverage reporting.
- Fix high-risk API test gaps.
- Add domain and request regression tests.

### Phase 2 — Critical domain workflows
- Cover account/profile rules.
- Cover permissions and ownership.
- Cover assessment, ranking, and skill-level calculation.
- Cover privacy-sensitive location and social rules.

### Phase 3 — Frontend foundation and coverage
- Improve frontend test helpers and coverage reporting.
- Add meaningful component and integration tests.
- Cover key user-facing workflows.

### Phase 4 — Integration/E2E
- Reuse existing system/E2E framework where possible.
- Add a small set of critical journeys.
- Integrate selectively into CI.

### Phase 5 — Security and CI
- Add authorization/privacy regression coverage.
- Improve CI quality gates and artifacts.
- Remove duplicated or unreliable checks.

### Phase 6 — k6
- Add local smoke test.
- Establish baseline.
- Add modest load test.
- Add optional scheduled CI run against approved non-production environment.

### Phase 7 — Documentation and acceptance
- Consolidate documentation.
- Publish commands and results.
- Record remaining risks and follow-up work.

The phases may overlap when the audit identifies a better order. Do not proceed with broad refactors merely to preserve this sequence.

## 51. Documentation

Update the existing canonical testing documentation. Include:

- Supported local setup.
- Required runtime versions.
- Environment variables.
- Database preparation.
- Frontend test commands.
- API test commands.
- System/E2E commands.
- Coverage commands and report locations.
- k6 installation and commands.
- Approved target environments and safety rules.
- How to add a new test.
- How to diagnose common failures.
- CI workflow links and expected checks.

Ensure documentation commands are verified and consistent with package scripts and Rails tasks.

## 52. Definition of done

The work is complete when:

- [ ] Both repositories have been audited, not just sampled.
- [ ] Existing tests and CI workflows are documented.
- [ ] Baseline failures are distinguished from new regressions.
- [ ] Duplicated and obsolete tests have been reviewed.
- [ ] High-risk business rules have meaningful regression coverage.
- [ ] Authentication, authorization, ownership, and privacy have targeted tests.
- [ ] Assessment, ranking consolidation, and skill-level boundaries are covered.
- [ ] Frontend tests cover critical user-visible behaviour.
- [ ] Integration/E2E tests cover a small number of valuable end-to-end journeys.
- [ ] Tests are deterministic and do not require live third-party services.
- [ ] Coverage reporting is reliable and thresholds are justified.
- [ ] CI runs the agreed quality gates.
- [ ] k6 can run locally without paid infrastructure.
- [ ] k6 targets and safety limits are documented.
- [ ] No load test targets production without explicit approval.
- [ ] Documentation is consolidated and commands are verified.
- [ ] Final report lists changes, tests run, results, and remaining risks.

## 53. Final report format

At completion, provide:

1. **Executive summary** — what improved and the overall result.
2. **Audit findings** — verified frontend/API test architecture and CI state.
3. **Changes made** — files and configuration changed, grouped by repository.
4. **Coverage** — before/after results where comparable, with important caveats.
5. **Test execution** — exact commands and pass/fail outcomes.
6. **k6** — scripts added, target environment, scenarios, and baseline results.
7. **CI** — workflow changes and how they run.
8. **Known limitations** — failures, flaky tests, skipped areas, and missing infrastructure.
9. **Follow-up recommendations** — prioritised next steps.

## 54. Master AI implementation prompt

> You are responsible for auditing and improving the BeachVolleyballHub testing strategy across the frontend and API repositories.
>
> Repositories:
> - Frontend: https://github.com/romalopes/beachvolleyballhub_frontend
> - API: https://github.com/romalopes/beachvolleyballhub_api
>
> This document is a suggested plan, not a rigid specification. You must inspect both complete repositories and verify the current implementation, test architecture, dependencies, scripts, CI workflows, and documentation before making changes. Earlier inventories, estimates, and examples in this document are not authoritative if the repositories now differ.
>
> **First, audit.** Map all existing tests, helpers, fixtures/factories, mocks, coverage settings, system/E2E tests, performance tests, CI jobs, and developer commands. Run the existing baseline where practical. Identify duplicated coverage, brittle tests, skipped tests, flakiness, missing business-rule coverage, and security/privacy gaps. Distinguish verified facts from assumptions.
>
> **Then propose.** Produce a prioritised plan based on risk and value. Reuse existing frameworks and conventions. Do not add a new framework or duplicate documentation without a clear reason. Explain any deviation from this plan.
>
> **Then implement in small steps.** Improve test reliability and add meaningful tests for critical API and frontend behaviour. Prioritise authentication, authorization, ownership, privacy, profiles, assessments, ranking consolidation, skill-level calculation, locations, social relationships, and other implemented core workflows. Do not invent requirements or test deferred features.
>
> **Add performance testing carefully.** If no existing equivalent is present, add a minimal k6 setup that runs locally and does not require a paid server. Use verified endpoints, the real authentication scheme, environment variables, dedicated test data, and conservative limits. Do not target production without explicit approval.
>
> **Maintain quality.** Keep tests deterministic, isolate third-party services, avoid brittle implementation-specific assertions, preserve existing security checks, and do not weaken application behaviour to satisfy tests. Run relevant checks after each logical change.
>
> **Report honestly.** Provide exact commands, results, coverage changes, CI changes, k6 outcomes, remaining gaps, and any assumptions. Do not claim a test passed unless it was actually executed successfully.
>
> If the current repository architecture or verified business rules conflict with this plan, stop and explain the discrepancy with evidence. Recommend the safest adjustment rather than blindly following the document.

---

**End of implementation plan.**
