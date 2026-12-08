# Phase 0 — Audit & Technical Proposal (IDENTITY-277)

## 1. Repository Audit Summary

**Date:** 2026-12-08
**Branch:** main (7135eca)
**API Repo:** beachvolleyballhub_api
**Frontend Repo:** beachvolleyballhub (React+Vite+Capacitor)

### 1.1 Existing Social Architecture
| Component | Status | Notes |
|-----------|--------|-------|
| `TournamentFollow` | ✅ Exists | Dedicated model, unique pair, no history on unfollow. Kept separate per plan §4.3. |
| `AccountProfile` visibility | ✅ Exists | public/private + section-level overrides. No "friends" level yet (§3.7 conflict). |
| `AccountLocation` visibility | ✅ Exists | Supports `public`, `friends`, `private` in DB. UI has "Friends (coming later)" disabled. |
| Notifications | ✅ Exists | `Notifications::Publisher` (idempotent, preference filtering), `WorkflowEvents` (dotted event types). No per-follower silencing. |
| AuthZ | ✅ Pundit | `ApplicationPolicy` + per-resource policies. `Current.user` = effective user (impersonation-aware). |
| Serialization | ✅ Custom | Model `as_public_json` + controller payload concerns (no serializer gem). |
| Testing | ✅ Minitest | Fixtures + model/controller/service tests. Frontend: Vitest. |

### 1.2 Key Findings vs Plan
- ✅ Plan's architecture matches repo conventions (Pundit, Minitest, payload concerns, no serializer layer).
- ✅ No polymorphic follow table exists — dedicated `account_follows` aligns with IDENTITY-249 Phase 9 decision.
- ✅ `AccountLocation.friends` visibility pre-wired in DB/UI, awaiting social graph.
- ⚠️ **Profile visibility conflict confirmed** (§3.7): repo has public/private + sections; plan assumed public-only.
- ⚠️ **Friendship uniqueness**: original plan suggested dual partial indexes (A→B + B→A) — these don't prevent cross-direction duplicates. Fixed with canonical unordered pair + single partial unique index (see Phase 1).

## 2. Product Decisions Applied

| # | Question | Decision | Rationale |
|---|----------|----------|-----------|
| 1 | §12.1 Profile visibility | **Keep** public/private + sections; social grants no extra access | Don't weaken existing privacy; reversible later |
| 2 | §12.2 Friends-visible locations | **Not enabled** in this impl | Explicit open question, needs owner sign-off |
| 3 | §12.3 Pending requests on block | Resolve as **`cancelled`** + `metadata: {reason: "blocked"}` | Preserves history without new enum/check-constraint |
| 4 | §12.4 Cooldown after ending friendship | **No cooldown** | Only declined requests trigger 30-day rule |
| 5 | §12.5 Friendship-ended notification | **Not sent** | Not confirmed; easy to add later |
| 6 | §12.6 Relationship state | **Separate endpoint** `GET /api/v1/accounts/:id/relationship` (`private, no-store`) | Public profile uses `public, max-age=60` cache — viewer data must not enter that cache |
| 7 | §12.7 Blocking scope | Social graph only (follows, requests, friendships, social notifications) | No user-to-user messaging surface to restrict |
| 8 | Decline notification | **Not sent** | Requester sees status in sent list |

## 3. Technical Architecture Decisions

| Area | Decision | Reference |
|------|----------|-----------|
| Friendship uniqueness | Canonical unordered pair (`account_a_id` = min, `account_b_id` = max) + single partial unique index `WHERE status IN ('pending','accepted')` | Phase 1 migration |
| Follow model | Dedicated `account_follows` (no polymorphic) | IDENTITY-249 Phase 9 |
| Block model | Directional storage (`blocker`/`blocked`), mutual check via `AccountBlock.blocked_between?` | Phase 1 migration |
| Silence | `silenced_at` on follow row (lost on unfollow/refollow) | Phase 1 migration |
| Notifications | Extend `Publisher` with `silence_actor:` opt-in for social event types only | Phase 3 |
| Relationship endpoint | Separate `GET /api/v1/accounts/:id/relationship` with `Cache-Control: private, no-store` | Phase 4 |
| Authorization | Pundit policies per resource (`FriendshipPolicy`, `AccountFollowPolicy`, `AccountBlockPolicy`) | Phase 2 |
| Testing | Minitest + fixtures (API), Vitest (frontend) | Conventions |

## 4. Implementation Sequence

1. **Phase 1** — Database & Domain Models (migrations, models, `SocialGraph` concern, model tests) ✅
2. **Phase 2** — Friendship Services & API (5 services, 2 controllers, Pundit, routes, tests) ✅
3. **Phase 3** — Notifications Integration (Publisher `silence_actor:`, `WorkflowEvents` social events, service calls, tests) ✅
4. **Phase 4** — API Security & Relationship State (IDOR protection, pagination, relationship endpoint, security tests) ✅
5. **Phase 5** — Documentation (this file + Phase 1-4 docs) 📝