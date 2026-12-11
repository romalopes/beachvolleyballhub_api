# Phase 3 — Friends-of-Friends Recommendations API

## Objective
Provide a simple, explainable recommendation list based primarily on mutual friends.

## Prompt
Implement friends-of-friends recommendations using the existing IDENTITY-277 social graph.

First inspect current friendship scopes, SocialGraph helpers, canonical pair indexes, account eligibility and the Phase 2 account-card DTO.

Do not create a new friendship/follow/block model.

For the current Account:
1. Derive accepted friends.
2. Derive candidates who are accepted friends of those friends.
3. Count distinct mutual friends.
4. Exclude the current account.
5. Exclude accepted friends.
6. Exclude pending requests in either direction.
7. Exclude candidates who cannot currently be requested because of the existing decline cooldown.
8. Exclude blocks in either direction.
9. Exclude ineligible, unclaimed or private accounts according to the approved eligibility contract.
10. Deduplicate by Account.
11. Order by mutual-friend count descending and use a deterministic tie-breaker.

Return the account-card DTO, mutual friend count and safe viewer-specific relationship/action state. Do not expose the identities of mutual friends unless a separate existing privacy rule permits it.

Performance:
- Use database aggregation rather than loading the full graph into Ruby.
- Avoid N+1 queries.
- Use distinct mutual counts.
- Paginate after grouping/ranking.
- Apply a maximum page size.
- Inspect query plans and add only justified indexes.

Do not implement persistent suggestion dismissal unless Phase 1 explicitly approved it.

Add Minitest coverage for all inclusion/exclusion rules, reverse-direction requests, multiple mutual friends, dual-role accounts, blocks, cooldown, pagination, deterministic ordering and query performance.

Document the ranking and why each exclusion exists.

Acceptance criteria:
- Suggestions are explainable and reproducible.
- No current friend/request/block is recommended.
- Mutual count is distinct.
- No duplicate account cards.
- No graph-wide Ruby loading or N+1 query pattern.
"""