# Phase 6 — Integrate Schedule (`/schedule`)

**Status:** 🗓️ Planned  
**Parent plan:** `../beachvolleyballhub-unified-calendar-plan.md` (§3.4, §7.4, §10 Phase 6)

## Goal

Make `/schedule` the combined schedule for both event types — the clearest combined schedule destination.

## Tasks

1. **Add tournament loading alongside existing training-session loading.** Current page fetches only `api.trainingSessions({ mine })`. Add `fetchAllTournamentPages` with `mine` (participation) for the personal view, and the displayed month range.

2. **Replace/evolve the training-only list into the shared compact month plus agenda** (`MonthAgendaCalendar`). The current page renders a simple `schedule-list` of cards with date blocks — replace with the shared calendar experience.

3. **Preserve the `My schedule only` filter and apply it to both APIs using participation semantics:**
   - Training: existing `mine` parameter (`policy_scope(TrainingSession).participated_by(profile)`).
   - Tournaments: existing `mine` participation filter (`TournamentParticipation`), **not** `relationship: ["following"]`.
   - Guests: hide or disable the personal-only control if the API cannot apply it meaningfully. Current code already renders the checkbox only `if (user)` — preserve that. Confirm route accessibility before changing behaviour.

4. **Confirm guest behaviour and private-session/tournament visibility.**

5. **Preserve cancelled training indicators and relevant status labels** (`statusLabel`, `isPrivateSession`).

6. **Keep detail navigation consistent** — `/training/:id` and `/tournaments/:slug`.

7. **Test personal and all-events views**, including accounts with no participating events (server returns empty list for accounts without a player profile — preserve that behaviour).

## Repo touchpoints

| File | Action |
|------|--------|
| `beachvolleyballhub/src/pages/Schedule.tsx` | Add tournament fetch; replace list with shared compact month + agenda; personal filter for both types; preserve guest hiding |
| `beachvolleyballhub/src/pages/Schedule.test.tsx` | Update tests for combined calendar + personal-schedule semantics |

## Acceptance criteria

- [ ] Schedule shows tournaments and training sessions together by default (subject to visibility rules)
- [ ] `My schedule only` applies to participation in BOTH resource types
- [ ] Followed tournaments are NOT included in personal schedule (unless product explicitly changes this)
- [ ] Guests do not see a misleading personal filter
- [ ] Cancelled training indicators and private-session tags preserved
- [ ] Detail navigation consistent with other pages
- [ ] Accounts with no participating events show a clear empty state
- [ ] Integration tests for all-events and personal-schedule states

## Deviations from plan

None anticipated. No new API endpoint expected — existing `mine` params suffice (plan §7.4, §11 Quality).

Proceed to Phase 7.
