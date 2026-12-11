# Phase 1 — Product Rules, DTO Contract and API Design

## Objective
Resolve the few product decisions and define one stable account-card contract before implementing search/recommendations.

## Decisions to Confirm

1. **Private profile discovery:** Recommended: only publicly visible AccountProfiles appear in general people search and friends-of-friends suggestions. If a different choice is desired, document the privacy implications.

2. **Accounts without AccountProfile:** Decide eligibility using current onboarding/claim rules. Never expose contact details as a fallback.

3. **Anonymous people search:** Decide whether search is authenticated-only. Recommended MVP: authenticated members only, unless there is a clear public acquisition requirement.

4. **Dismiss suggestions:** Recommended MVP: no persistent dismissal model. A sent request or accepted friendship naturally removes a candidate.

5. **Location:** Do not add location ranking/filtering in MVP. Only return a location if already public and needed for the card.

6. **Role filters:** Include Player and Coach filters if the account's active, non-merged profiles support them. A dual-role account remains one result.

## Prompt
Based on the completed Phase 0 audit, define the smallest safe API and frontend contract for People & Connections.

Do not implement code yet.

Define:
- One account-card DTO reusable by friends preview, suggestions and people search where practical.
- Exact account eligibility rules.
- Public/private profile handling.
- Unclaimed/staff-created account exclusion.
- Role aggregation and deduplication.
- Search parameters, minimum query length, maximum length and pagination.
- Friends-of-friends recommendation rules and deterministic ranking.
- How the existing friendship state and cooldown affect actions.
- How blocks are enforced in both directions.
- Whether the response includes batched viewer relationship state.
- Cache-control requirements.
- Error/empty-state behaviour.

Inspect existing DTO and pagination conventions and follow them. Do not introduce a serializer gem or new architectural layer if the repository does not use one.

**Acceptance criteria:**
- One canonical account identity per result.
- No duplicate Player/Coach accounts.
- No private fields in list DTOs.
- No reuse of privileged roster search.
- No new social relationship model.
- API and frontend contract agreed before implementation.
