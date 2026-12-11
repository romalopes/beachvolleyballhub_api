# Phase 6 — People Discovery Page and Navigation

## Objective
Add `/people` discovery page with server-side search and pagination.

## Prompt
Add `/people` only after checking for a newer route/page that already serves this purpose.

The page should:
- Be responsive.
- Use server-side search and pagination.
- Offer `All`, `Players`, `Coaches` filters only if the API supports them.
- Display one account card per person.
- Link to the existing public profile (`/profiles/:slug`).
- Show relationship-aware actions without exposing hidden relationship data.
- Have loading, empty, error and retry states.
- Avoid issuing requests for every keystroke (debounce and cancel/ignore stale requests).
- Keep query/filter/page state in URL search parameters where consistent with existing app patterns.

Add a People/Discover navigation item only if the current sidebar structure and product hierarchy support it. Avoid duplicating Friends or Friend Requests navigation.

Add Vitest tests for query changes, filters, pagination, debounce/stale response behaviour, empty/error states, duplicate accounts and profile navigation.

Acceptance criteria:
- Search is server-side.
- URL state can be shared/reloaded.
- No duplicated profile results.
- Social action state is correct.
- Existing social navigation remains coherent.