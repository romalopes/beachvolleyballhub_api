# BeachVolleyballHub --- Issue #271: Slug-Based Resource URLs

## Phased Implementation Plan

**Repository:** `romalopes/beachvolleyballhub_api`  
**Related frontend:** `romalopes/beachvolleyballhub_frontend`  
**Issue:** [#271 --- Use slugs instead of database IDs in URLs](https://github.com/romalopes/beachvolleyballhub_api/issues/271)  
**Document status:** Phased implementation specification  
**Prepared:** 28 November 2026  

---

## Table of Contents

| Phase | Title | Status |
|-------|-------|--------|
| 0 | Full Repository Audit and Implementation Design | Not Started |
| 1 | Standardise the Slug Foundation | Not Started |
| 2 | Account Slugs | Not Started |
| 3 | Organisation Slugs | Not Started |
| 4 | PlayerProfile and CoachProfile Slugs | Not Started |
| 5 | TrainingSession and Tournament Slugs | Not Started |
| 6 | Group Slugs | Not Started |
| 7 | TrainingTemplate and TrainingSeries Slugs | Not Started |
| 8 | Court Slugs | Not Started |
| 9 | Analysis Slugs | Not Started |
| 10 | Finalisation and Documentation | Not Started |

---

## Phase 0 — Full Repository Audit and Implementation Design

**Goal:** Establish the exact current implementation and produce a safe dependency plan.

**Tasks:**

1. Inspect API models, concerns and migrations.
2. Inventory all current slug and public-slug implementations.
3. Inspect routes and controller lookup patterns.
4. Inspect serializers and response payloads.
5. Inspect account, organisation, player and coach profile lifecycle.
6. Inspect profile claim and merge behaviour.
7. Inspect training, tournament and location resources.
8. Inspect frontend routes, API clients and link construction.
9. Identify email, notification, job and external link generation.
10. Identify resources that should not receive slugs.
11. Confirm route names and exact model names.
12. Produce a dependency map and phased migration proposal.

**Deliverables:**

- Model/slug inventory.
- Route/controller inventory.
- Frontend ID-reference inventory.
- External-link inventory.
- Merge and alias dependency analysis.
- Confirmed scope and implementation order.
- Test plan.

**Acceptance criteria:**

- No source code or database changes.
- Every in-scope model is confirmed to exist.
- Every in-scope route and controller is identified.
- Current numeric-ID dependencies are documented.
- Existing slug behaviour and risks are documented.
- Any discrepancy between this plan and repository reality is reported.

**Key design note:** This phase is read-only. No schema or application changes should be made. The audit must produce enough information to populate the inventory tables used by all subsequent phases.

---

## Phase 1 — Standardise the Slug Foundation

**Goal:** Establish one reusable and safe slug mechanism.

**Tasks:**

1. Review the Phase 0 audit and agree on the common interface.
2. Refactor the existing `Sluggable` concern without breaking existing models.
3. Implement canonical normalisation (lowercase, hyphens, remove punctuation, collapse repeated hyphens).
4. Generate a slug only when a new record needs one (on creation, not on update).
5. Stop automatic slug regeneration when source attributes change.
6. Implement deterministic collision handling (first record: `slug`, second: `slug-2`, third: `slug-3`).
7. Add database uniqueness protection for each applicable table (unique index on `slug` per resource type).
8. Implement a shared resolver for current slugs, aliases and legacy numeric identifiers.
9. Implement alias persistence or the selected history design (shared `slug_aliases` table).
10. Ensure `to_param` returns the canonical slug for slug-enabled records.
11. Add unit tests for generation, normalisation, collisions, immutability and aliases.
12. Migrate existing slug-enabled models to the standard behaviour.

**Acceptance criteria:**

- Existing slugs do not unexpectedly change when source names change.
- Changing a source name does not change the slug.
- New records receive valid unique slugs.
- Concurrent slug collisions are safely handled (database unique index as final guard).
- Database indexes prevent duplicate canonical slugs.
- `to_param` returns the canonical slug for slug-enabled records.
- Numeric lookup remains supported (legacy numeric IDs still work).
- Existing models using the concern continue to pass tests.
- AssessmentSession `public_slug` behaviour remains unchanged.

**Architectural guidelines (consolidated, referenced by all phases):**

---

## Phase 2 — Account Slugs

**Goal:** Introduce safe public Account identifiers.

**Tasks:**

1. Confirm Account public identity and profile display-name rules.
2. Add or standardise Account slug storage.
3. Use an explicit public username if supported; otherwise use the approved public display-name fallback.
4. Never derive a slug from email or email local-part.
5. Handle duplicate names without exposing private information (use deterministic suffixes).
6. Update Account serializers to include `slug` field alongside `id`.
7. Update Account show/update controller lookup to resolve slugs, aliases and legacy numeric IDs using the shared resolver.
8. Preserve numeric-ID requests for backward compatibility.
9. Add authorisation and privacy tests.
10. Update Account links only after API support is ready.

**Acceptance criteria:**

- Every Account has a valid unique slug.
- Email changes do not change the slug.
- Display-name changes do not automatically change the slug.
- Slugs contain no private contact data.
- Both slug and legacy numeric lookup work.
- Existing Account permissions remain unchanged.

**Key decisions:**

- Account slug source preferred order: (1) explicit public username, (2) display-name-derived slug under documented policy, (3) deterministic suffix if not unique.
- The Account public slug must not expose private contact details. The implementation must not use a hidden email value as a fallback.

- A slug is a public identifier; a database ID remains the internal identifier.
- Slugs are generated automatically when a record is created.

---

## Phase 3 — Organisation Slugs

**Goal:** Standardise Organisation URLs using stable slugs.

**Tasks:**

1. Inspect current Organisation slug implementation and migration history.
2. Preserve all current slugs exactly (do not bulk-change existing URLs).
3. Remove automatic regeneration on name changes (name change must not change slug).
4. Add alias support for explicit changes (create old slug as alias when changing to new slug).
5. Confirm uniqueness scope (unique per organisation table, not globally unique across all resource types).
6. Update Organisation controller lookup and routes to support canonical slugs, aliases and legacy numeric IDs.
7. Update serializers to include `slug` field.
8. Check organisation hierarchy, memberships and ownership — ensure child resources remain scoped to the correct Organisation.
9. Update nested routes and parent-child checks.
10. Backfill only records that lack a slug (do not bulk-change existing records).

**Acceptance criteria:**

- Existing Organisation URLs continue to resolve (both slug and numeric ID forms).
- Name changes do not change the slug.
- Explicit slug changes preserve the old URL as an alias (old slug redirects/resolves to canonical record).
- Organisation permissions and membership checks remain unchanged.
- Nested resources remain scoped to the correct Organisation.

**Key decisions:**

- Organisation slug source: `name` field, normalised to lowercase with hyphens.
- Changing an organisation name must not regenerate its slug. Explicit slug changes must be authorised and create an alias transactionally.

---

## Phase 4 — PlayerProfile and CoachProfile Slugs

**Goal:** Give Player and Coach profiles stable public identifiers, including profiles not yet claimed by an Account.

**Tasks:**

1. Confirm actual profile models and their lifecycle (claimed vs unclaimed).
2. Confirm how unclaimed profiles are represented (exists without Account linkage).
3. Select a public profile-name source (display name, username, or other approved field).
4. Add slugs independently of Account linkage (slug generation must not require an Account to exist).
5. Handle duplicate names safely (deterministic suffixes; no private data in suffixes).
6. Update serializers and controllers to include and resolve slugs.
7. Preserve profile claim and invitation behaviour (claiming an Account must not unexpectedly change the profile slug).
8. Integrate slug aliases with profile merge/canonical-record behaviour (when a profile is merged, every old slug must resolve to the canonical surviving profile).
9. Ensure historical profile URLs resolve to the surviving canonical profile.
10. Preserve assessments, training participation, comments, ownership and history.
11. Test privacy and visibility policies.

**Acceptance criteria:**

- Claimed and unclaimed profiles have valid unique slugs.
- Creating or claiming an Account does not unexpectedly change the profile slug.
- Duplicate names are handled without private data.
- Merging profiles preserves old URLs (old slugs resolve to canonical surviving profile).
- Alias resolution returns the canonical profile.
- Existing permissions and profile ownership rules remain intact.

**Key decisions:**

- Profile slug lifecycle must not depend on an Account existing. Profiles may be created before a person registers or claims the profile.
- If two profiles have the same display name, use deterministic suffixes (e.g., `display-name`, `display-name-2`).
- Do not append sensitive details such as email addresses, phone numbers or dates of birth to resolve collisions.
- When a profile is merged into another profile, preserve the old slug as an alias to the canonical profile.

---

## Phase 5 — TrainingSession and Tournament Slugs

**Goal:** Give Training Sessions and Tournaments stable public identifiers based on their titles.

**Tasks:**

1. Confirm actual model names and route structures for Training Sessions and Tournaments.
2. Select a title/source for slug generation (training session title, tournament name).
3. Add slugs with stability guarantees (name changes must not change the slug).
4. Update controllers to resolve by slug (with fallback to numeric ID).
5. Update serializers to include `slug` field.
6. Ensure legacy numeric URLs continue to work.
7. Test that training/tournament pages are accessible via both slug and numeric ID.

**Acceptance criteria:**

- Training Sessions and Tournaments have valid unique slugs.
- Training/Tournament URLs use slugs for public navigation.
- Legacy numeric URLs (`/training_sessions/123`, `/tournaments/456`) continue to work.
- Name changes do not automatically change the slug.
- Explicit slug changes (if supported) preserve old slug as alias.

**Key decisions:**

- Slug source: title/name field, normalised consistently.
- Stability guarantee: slug does not change when title/name changes. This is a core principle adopted from the foundation phase.
- Both `id` and `slug` returned in API responses during transition period.

---

## Phase 6 — Group Slugs

**Goal:** Determine if Group is a public resource and add slugs if applicable.

**Tasks:**

1. Confirm whether Group is a public resource (has public-facing URLs).
2. If yes, confirm actual model and route structure.
3. Add slugs with appropriate stability and source rules.
4. Ensure backward compatibility with numeric IDs.

**Acceptance criteria:**

- Depends on audit findings from Phase 0.
- If Group is a public resource: Group URLs use slugs; legacy numeric URLs work.
- If Group is not a public resource: Document the decision; no slug work needed.

**Key decisions:**

- To be determined during Phase 0 audit. Groups may be internal organisational units without public URLs, in which case slugs are not needed.

---

## Phase 7 — TrainingTemplate and TrainingSeries Slugs

**Goal:** Give Training Templates and Training Series stable public identifiers.

**Tasks:**

1. Confirm actual model names and their public route status.
2. If public routes exist, add slugs based on name/title.
3. Update controllers, serializers and routes as needed.
4. Ensure backward compatibility.

**Acceptance criteria:**

- Depends on audit findings.
- If models exist with public routes: slugs added with stability guarantees.
- If no public routes: document; no work needed.

**Key decisions:**

- To be determined during Phase 0 audit.
- A slug does not change merely because the record's name or title changes.
- Explicit slug changes are controlled, authorised operations.
- Old slugs remain resolvable through aliases or redirects.
- Slug uniqueness is enforced by the database, not only by application-level checks.
- Account slugs must not be generated from email addresses.
- Player and Coach profiles must have slugs independently of whether they are claimed or linked to an Account.

---

## Phase 8 — Court Slugs

**Goal:** Give Courts stable public identifiers within their parent Location.

**Tasks:**

1. Confirm actual Court model and its relationship to Location.
2. If Courts have public routes, add name-based slugs.
3. Update controllers to resolve Court by slug within parent Location.
4. Ensure backward compatibility.

**Acceptance criteria:**

- Depends on audit findings.
- If Courts have public routes: name-based slugs with unique constraint per location.

**Key decisions:**

- To be determined during Phase 0 audit. Courts may be internal venue organisations without public URLs.
- Explicit slug changes are controlled, authorised operations.
- Old slugs remain resolvable through aliases or redirects.
- Slug uniqueness is enforced by the database, not only by application-level checks.
- Account slugs must not be generated from email addresses.
- Player and Coach profiles must have slugs independently of whether they are claimed or linked to an Account.
- Merging profiles must preserve old URLs and resolve them to the canonical record.
- Legacy numeric URLs should continue to work during migration and, preferably, indefinitely.
- API responses should return both `id` and `slug` during the transition and likely as the long-term contract.
- Authorisation must be based on the resolved database record and its ownership/permissions, never on the slug itself.

---

## Phase 9 — Analysis Slugs

**Goal:** Give Analysis records stable public identifiers with privacy guarantees.

**Tasks:**

1. Confirm actual Analysis model and its visibility rules.
2. If public routes exist, add title/approved public label–based slugs.
3. Ensure privacy rules are enforced (never leak private assessment details in title/body/slug).
4. Update controllers, serializers and routes as needed.

**Acceptance criteria:**

- Depends on audit findings.
- If Analyses have public routes: slugs with privacy-enforcing rules.
- Privacy check: assessment/analysis content never leaked in preview/slug.

**Key decisions:**

- To be determined during Phase 0 audit. Analysis privacy is a critical consideration.

---

## Phase 10 — Finalisation and Documentation

**Goal:** Consolidate all slugs, ensure consistency, and produce complete documentation.

**Tasks:**

1. Review all completed phases for consistency in slug format, collision handling, alias design, and resolver behaviour.
2. Resolve any discrepancies or unresolved decisions from earlier phases.
3. Produce final migration guide covering all phases in order.
4. Ensure all test suites pass for slug-related functionality.
5. Produce documentation for operators and developers.

**Acceptance criteria:**

- All in-scope resources have slugs with consistent format and behaviour.
- All legacy numeric URLs are supported alongside slugs.
- Migration guide documents the complete path from Phase 0 through Phase 10.
- All test suites pass for slug generation, resolution, collision handling and alias behaviour.
- Operator documentation explains how to run migrations, backfill slugs, and handle alias behaviour.

**Key design decisions (final consolidation):**

- **Slug format consistency**: All slugs follow the same canonical format (lowercase, hyphens, no punctuation, maximum length).
- **Collision handling**: Deterministic numeric suffix approach (slug, slug-2, slug-3) used consistently across all resource types.
- **Alias table**: Shared `slug_aliases` design used consistently; old slugs always resolve to canonical records.
- **`to_param` guidance**: Returns canonical slug for slug-enabled records; controllers use shared resolver for lookups.
- **`public_slug` separation**: AssessmentSession's `public_slug` remains separate and conceptually distinct (for share-token access).
- **Legacy numeric URL support**: All numeric IDs continue to work indefinitely; new links use slugs.
- **Authorisation based on resolved record**: Always resolve the resource first, then apply existing authorisation rules based on the database record, never on the slug itself.