# Phase 5 — Homepage People & Connections

## Objective
Integrate compact social previews into the existing homepage without disrupting its dashboard features.

## Prompt
Update `src/pages/Home.tsx` to include People & Connections.

First inspect the entire current Home component and its tests. Preserve all existing weather, geolocation, location search, Places to Play, Upcoming Agenda, calendar and volleyball-resource behaviour.

Add:

**My Friends**
- Fetch from the existing accepted-friend endpoint with a small page size (suggested maximum 8).
- Reuse the account card.
- Link to `/friends`.
- Show a useful empty state with a link to discover people.

**People You May Know**
- Fetch from the new recommendations endpoint (suggested maximum 5).
- Show mutual-friend count.
- Use existing friendship actions and relationship state.
- Link to `/people` for more.

**Find People**
- Add a compact search field.
- Search the approved discovery endpoint.
- Show a small result preview or navigate to `/people?q=...`.
- Avoid duplicate search logic if the full discovery page can own the query state.

**Friend requests**
- Decide whether to show a small preview/count using existing `getPendingFriendRequestCount` and/or request list.
- Do not create another request state store or notification mechanism.

UX:
- Keep sections compact and responsive.
- Use independent loading/error states.
- Social API failure must not break the rest of Home.
- Do not call authenticated social endpoints for logged-out users.
- Avoid unnecessary requests on every Home render.
- Respect current feature flags and mobile layout.
- Use the existing design system and avoid introducing a new visual language.

Add/extend Home tests for authenticated, unauthenticated, no-friends, no-suggestions, API failure, loading and responsive rendering. Confirm the page still renders all existing dashboard content.

Acceptance criteria:
- Existing Home functionality remains intact.
- Social sections fail independently.
- Empty states are helpful.
- No duplicate network requests on ordinary rerenders.
- Mobile and desktop layouts remain usable.