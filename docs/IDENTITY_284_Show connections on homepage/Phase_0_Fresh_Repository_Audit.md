# Phase 0 — Fresh Repository Audit and Baseline

## Objective
Establish the exact current state of both repositories and compare it with this plan. This is mandatory before coding.

## Instructions
> You are working on BeachVolleyballHub, a React/Vite/TypeScript frontend and Rails API.
> 
> Repositories:
> - `romalopes/beachvolleyballhub_frontend`
> - `romalopes/beachvolleyballhub_api`
> 
> Task: perform a complete, read-only audit for the proposed homepage People & Connections feature. Do not modify code.
> 
> Inspect both repositories, not just the files named in this plan. Read the current social implementation, public-profile implementation, homepage, account identity models, routes, policies, API clients, tests, fixtures, migrations, and any existing discovery/search functionality.
> 
> Specifically inspect:
> - `Friendship`, `AccountFollow`, `AccountBlock`, `SocialGraph`
> - Friendship/follow/block services, controllers, policies and payload concerns
> - `Account`, `AccountProfile`, `PlayerProfile`, `CoachProfile`, `ContactDetail`, account/user ownership and claim status
> - `PublicProfilesController`, profile policies, public serialization, slug resolution and cache headers
> - Account locations and their visibility rules
> - Existing `/accounts/search`, player/coach search and any people/member search
> - `Home.tsx`, `Friends.tsx`, `FriendRequests.tsx`, `Followers.tsx`, `Following.tsx`, `BlockedAccounts.tsx`
> - `App.tsx`, `nav-config.ts`, `api.ts`, public profile components and social action components
> - Current test files, test commands, fixtures and known baseline failures
> 
> Produce an audit report with:
> 1. Exact branch and commit SHA for both repositories.
> 2. Existing functionality that can be reused.
> 3. Existing functionality that is incomplete or broken.
> 4. Duplicate models, methods, DTOs, components, API calls or page logic.
> 5. Search endpoints and their authorization/data eligibility.
> 6. Profile visibility and block/privacy enforcement.
> 7. Account/PlayerProfile/CoachProfile cardinality and unclaimed-account rules.
> 8. Existing query/pagination conventions and indexes relevant to recommendations/search.
> 9. Frontend route/navigation and homepage layout constraints.
> 10. Test baseline, including failures that predate this work.
> 11. A file-by-file proposal identifying reuse, modification, creation and deletion (deletion only if clearly safe).
> 
> Explicitly compare the findings with this document. Mark each proposal `confirmed`, `already exists`, `not applicable`, `conflicts with current code`, or `requires product decision`.
> 
> Do not implement anything. Do not invent repository findings. Cite exact file paths and relevant classes/methods in the report.
> 
> **Deliverables:**
> - `PHASE_00_AUDIT_REPORT.md`
> - Updated implementation proposal.
> - Current test baseline and exact commands.
> 
> **Acceptance criteria:**
> - Both repos inspected.
> - No code modified.
> - All relevant current implementations and duplication documented.
> - No endpoint/model proposed before the audit checks for an existing equivalent.
