# Phase 8 — Security, Privacy, Performance and Regression Audit

## Objective
Verify that discovery does not become a privacy bypass or degrade the social graph.

## Prompt
Perform a final cross-repository security and regression audit for People & Connections.

Test the complete behaviour from API request to frontend action.

Security/privacy cases:
- Private AccountProfile excluded from discovery according to approved policy.
- No private profile sections in cards.
- No private location in cards.
- No email, phone, address or date of birth in search/recommendation payloads.
- Unclaimed/staff roster accounts excluded.
- Blocker cannot discover/interact with blocked account and vice versa according to the established block policy.
- Following does not grant friends-only visibility.
- Friendship does not grant access to private sections.
- Public profile cache never contains viewer-specific relationship state.
- Relationship endpoint remains private/no-store.
- Account ID/slug tampering cannot access another member's private data.

Social correctness:
- Existing friends are excluded from suggestions.
- Pending requests in either direction are excluded.
- Decline cooldown is respected.
- Cancelled requests do not incorrectly trigger cooldown.
- Mutual friends are counted distinctly.
- Dual-role accounts appear once.
- Blocking cleanup remains transactional and unblocking does not restore deleted relationships.
- Silencing affects notification delivery only.

Performance:
- No N+1 account/profile/avatar queries.
- No per-card relationship endpoint requests.
- Search and suggestions are paginated.
- Query plans are reviewed with representative data.
- Indexes are justified by measured query patterns.

Frontend:
- Mobile and desktop.
- Logged-in and logged-out.
- Empty/loading/error/retry states.
- Stale search responses.
- No broken existing Home widgets.
- Existing public profile links and social actions work.

Run all relevant API and frontend tests, build, lint and type checks available in the repositories. Compare results with the Phase 0 baseline and separate pre-existing failures from regressions introduced by this work.

Produce a final audit report with exact commands, results, known limitations and any deferred work. Do not claim success for checks that were not run.

Acceptance criteria:
- Privacy and block rules are tested at API level.
- Performance is measured, not assumed.
- Existing functionality is regression-tested.
- Baseline failures are distinguished from new failures.