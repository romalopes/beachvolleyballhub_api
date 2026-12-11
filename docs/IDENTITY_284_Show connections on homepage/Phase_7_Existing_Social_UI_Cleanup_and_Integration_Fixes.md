# Phase 7 — Existing Social UI Cleanup and Integration Fixes

## Objective
Fix confirmed gaps and remove only useful duplication.

## Prompt
Review and improve the existing social management pages after the new People & Connections flow is integrated.

Confirmed items to address:

1. `src/pages/Friends.tsx`: implement the existing Unfriend button using `api.endFriendship`. Handle confirmation, pending state, errors and list refresh/removal.

2. `src/pages/FriendRequests.tsx`: consolidate duplicate tab-triggered fetch effects so tab changes do not issue duplicate requests. Preserve URL tab state and pagination.

3. Review Friends, Followers, Following and Blocked search behaviour. Search currently appears to filter only the currently fetched page in at least Friends and Followers. Do not label this as complete global search. Either add safe server-side filtering where justified or clearly scope the UI search to the loaded page.

4. Identify repeated loading/error/empty/pagination/account-card markup. Extract small reusable components/hooks only where this improves consistency and does not create a generic component with many domain conditionals.

5. Check whether social list DTOs and public profile cards can share the new account-card type without exposing private data.

6. Verify all links use the account slug/id profile route consistently.

Preserve existing social product rules and API behaviour. Do not rewrite.

Acceptance criteria:
- Unfriend button in Friends.tsx calls `api.endFriendship` and handles the response correctly.
- FriendRequests.tsx has consolidated fetch lifecycle with no duplicate requests on tab changes.
- Social list search is properly scoped (either server-side or clearly limited to loaded page).
- Reused account-card type works across friends, suggestions and search without exposing private data.
- All profile links use `account.slug || account.id` consistently.