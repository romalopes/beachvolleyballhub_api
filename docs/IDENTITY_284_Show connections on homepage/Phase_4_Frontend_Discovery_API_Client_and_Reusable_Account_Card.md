# Phase 4 — Frontend Discovery API Client and Reusable Account Card

## Objective
Add typed client support and reusable UI without rewriting existing social pages.

## Prompt
Implement frontend support for the approved Phase 2 and Phase 3 API contracts.

Inspect `src/api.ts`, existing `AccountSummary`, `FriendshipSummary`, `PublicProfileData`, `RelationshipState`, profile links and `SocialActions.tsx`.

## Requirements
- Add typed API methods for people search and suggestions.
- Reuse the existing API transport/auth/error handling.
- Avoid direct fetch calls inside components.
- Create or extend one compact account-card DTO type rather than duplicating similar types.
- Create a reusable account card only if it reduces real duplication.
- Support avatar fallback and accessible image text.
- Show both Player and Coach labels when an account has both.
- Show mutual-friend count only when returned by the API.
- Link to `/profiles/${slug || id}` using the existing contract.
- Render relationship-aware actions using the existing social API methods and safe state.
- Do not fetch relationship state separately for every card if the list endpoint already returns safe batched state.
- Handle pending received/sent requests, accepted friendship, cooldown and blocked state correctly.
- Keep public profile navigation as the single profile destination.

Add Vitest tests for the API client mapping and account card behaviour. Do not implement the homepage or discovery page yet.

Acceptance criteria:
- No duplicated API transport.
- No one-request-per-card relationship loading.
- Correct dual-role presentation.
- Correct profile URL.
- Accessible loading/action/error behaviour.