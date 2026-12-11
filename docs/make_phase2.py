import os
base = "IDENTITY_284_Show connections on homepage/"

phase2 = """# Phase 2 - API Member Discovery/Search

## Objective
Implement safe member search without weakening the existing staff/roster search endpoint.

## Prompt
Implement the approved public/member discovery search API using the Phase 0 audit and Phase 1 contract.

Requirements:
- Reuse existing account/profile query patterns where safe.
- Do not change the authorization of AccountsController#search; it is a content-manager roster search and may include unclaimed accounts.
- Search eligible member Accounts only.
- Respect public profile visibility.
- Exclude accounts blocked in either direction.
- Exclude unclaimed/staff-created roster records.
- Return one result per Account, even if it has multiple active PlayerProfiles or CoachProfiles.
- Support approved role filters.
- Use safe case-insensitive matching and escape SQL wildcard input.
- Enforce minimum/maximum query length and page-size limits.
- Use deterministic ordering and server-side pagination.
- Preload/aggregate card data to avoid N+1 queries.
- Return only the approved compact account-card DTO.
- Do not return email, phone, address, date of birth, private locations, or private profile data.

Follow existing Rails controller, policy, service/query-object and error conventions. Add only the smallest justified abstraction.

Add Minitest coverage for:
- Anonymous/authenticated access according to the approved decision.
- Public and private profiles.
- Unclaimed and ineligible accounts.
- Name and username/slug search.
- Player-only, coach-only and dual-role accounts.
- Duplicate prevention.
- Blocks in both directions.
- Query escaping and invalid/short/long terms.
- Pagination and stable ordering.
- No private fields in JSON.
- Query efficiency/N+1 behaviour.

Update API documentation and route tests. Do not add frontend code in this phase.

Acceptance criteria:
- Existing roster search behaviour unchanged.
- Search returns only eligible member accounts.
- One account appears once.
- Privacy and block rules are enforced server-side.
- Tests cover both positive and negative cases.
"""

with open(os.path.join(base, "Phase_2_API_Member_Discovery_Search.md"), "w") as f:
    f.write(phase2)
print("Phase 2 created:", os.path.getjoin(base, "Phase_2_API_Member_Discovery_Search.md") if os.path.getjoin else "check manually")
