# Beach Volleyball Hub — Detailed UI Design Migration Execution Plan

**Date:** 16 December 2026  
**Status:** Proposed execution plan; verify against current repositories before implementation  
**Related issue:** https://github.com/romalopes/beachvolleyballhub_api/issues/278  
**Frontend:** https://github.com/romalopes/beachvolleyballhub_frontend  
**API:** https://github.com/romalopes/beachvolleyballhub_api  
**Companion:** `beachvolleyballhub_ui_design_migration_plan.md`

## 1. Purpose and operating rules

This document expands the high-level migration plan into implementation tasks, phase gates, AI-agent prompts, tests, risks and release criteria. It is intended for Codex, Cline, Cursor or another coding agent.

Do not treat this as permission for a blind rewrite. First inspect the current repositories and identify discrepancies between this plan and the actual code.

Rules:

1. Record repository remotes, default branches and exact commit SHAs.
2. Check working-tree status before making changes.
3. Preserve all uncommitted and untracked user work. Never reset, clean, stash or overwrite it without permission.
4. Complete the audit and obtain design approval before broad implementation.
5. Work in small, reviewable phases and commits.
6. Preserve business rules, API contracts, permissions, privacy and offline behaviour.
7. Do not add Bootstrap, Tailwind or another UI framework.
8. Improve the existing CSS architecture rather than replacing it wholesale.
9. Keep the existing logo and brand symbol unchanged.
10. Do not claim tests passed unless they were actually run.
11. Separate pre-existing failures from migration-introduced failures.
12. Do not mark the migration complete while critical routes, states or accessibility issues remain.

## 2. Product and design decisions

### 2.1 Ocean Performance

**Day:** warm sand-inspired neutral background, warm-white surfaces, deep navy text, ocean primary actions and restrained sunset accents.

**Night:** deep ocean-blue background, layered blue surfaces, warm near-white text, soft blue-grey secondary text, brighter ocean interactive accents and restrained turquoise or muted gold.

Both themes share the same component anatomy, hierarchy, spacing, typography and interaction patterns. Keep the existing logo. Retain Inter unless a reviewed prototype demonstrates a clear reason to change it. Use existing Lucide icons where suitable.

Avoid decorative beach scenes, palm trees, court illustrations, sand textures, pervasive gradients, excessive glow, novelty animations, forced uppercase headings and turning every section into a card.

### 2.2 Appearance preferences

| Preference | Behaviour |
|---|---|
| `light` | Always Day |
| `dark` | Always Night |
| `system` | Follow `prefers-color-scheme` |
| `automatic` | Switch using local sunrise/sunset |

Recommended default: Automatic, subject to owner approval. Persist the raw preference, not merely the resolved `day`/`night` value. Use existing location infrastructure where appropriate; do not request precise location permission solely for theme selection. If sunrise/sunset cannot be resolved, use a documented System fallback.

### 2.3 Scope boundaries

This is a visual/interaction migration, not a domain rewrite. Preserve authentication, ownership, roles, permissions, organisation membership, group access, location privacy, public-profile rules, assessment/ranking calculations, tournament/training workflows, weather calculations and preferences, Hire Analysis statuses, billing semantics, offline caching and synchronisation. Propose any required domain/API changes separately for approval.

## 3. Delivery gates

| Gate | Required evidence |
|---|---|
| G0 — Baseline | Branch/SHA, working-tree status, build and test baseline |
| G1 — Audit | Route, component, CSS, state, theme and test inventories |
| G2 — Design | Approved tokens, typography, patterns and prototypes |
| G3 — Foundation | Semantic tokens, resolver, preference behaviour and tests |
| G4 — Shell | Navigation, responsive shell and shared components |
| G5 — Features | Each feature family migrated and regression-tested |
| G6 — Platform | Responsive, accessibility, PWA and Capacitor evidence |
| G7 — Release | Full regression, cleanup and documentation |

A phase may be split into multiple pull requests. Do not consider a phase complete just because CSS changed.

---

# PART A — DISCOVERY AND DESIGN

## 4. Phase 0 — Repository safety and baseline

### Tasks

- Confirm remotes, default branches, current SHAs and commit dates for both repositories.
- Check working-tree status, untracked files and local modifications.
- Confirm frontend/API branch compatibility.
- Inspect `package.json` and run available build, TypeScript, lint, unit, component and end-to-end scripts.
- Record exact commands, exit codes, output and environment limitations.
- If API work may be required, record Rails/Ruby versions and run relevant existing tests without changing code.
- Capture representative current screenshots at desktop, tablet and mobile sizes: Home, navigation, complex form, dense grid/table, public profile, organisation tree, weather/map and admin.
- Record existing failures separately from new failures.

### Deliverable

Create `docs/ui-migration/baseline.md` with SHAs, branch status, commands/results, existing failures, screenshots and risks.

### AI prompt

> Inspect the BVBH frontend and API repositories without modifying files. Confirm remotes, default branches, SHAs, working-tree status and untracked files. Do not reset, clean, stash or overwrite user work. Inspect package scripts and run available build, type-check, lint and test commands. Record Rails/Ruby versions and relevant API test status if API work may be needed. Capture representative current UI states at desktop and mobile sizes. Produce a baseline report with exact commands, results, pre-existing failures and risks. Do not start the redesign.

## 5. Phase 1 — Complete application audit

### 5.1 Route inventory

Build this from actual router configuration and nested routes, not the number of page files. For each route record:

- Path and rendered page/component.
- Layout and nested views.
- Public/authenticated status.
- Roles and ownership requirements.
- Navigation entry and active-state behaviour.
- Loading, empty, populated and error states.
- Selected, disabled, validation and confirmation states.
- Responsive risks (tables, grids, media, maps, overflow).
- Theme risks and hardcoded colours.
- Existing tests and gaps.

### 5.2 Feature-family checklist

Audit at least:

- Shell, sidebar, mobile navigation, notifications.
- Home, widgets, shortcuts and activity.
- Locations, default/current location, maps.
- Weather summary, detail, preferences and sharing.
- Places to Play and discovery.
- Skills, drills, video and analysis.
- Training sessions, templates, plans, series, recurrence and schedules.
- Calendars, tournaments, divisions and related forms.
- Player/coach profiles, identity, account settings and profile merge.
- Public profiles, portfolio and media.
- Organisations, hierarchy/tree, groups and memberships.
- Friends, followers, follow, silence and block.
- Assessments, definitions, sessions, rosters and score grids.
- Ranking consolidation and displays.
- Hire Analysis request/assignment/status flows.
- Subscriptions, invoices and billing.
- Admin, curator, resource management and access control.
- Settings, contact, support, logs and diagnostics.
- Login, signup, verification, password reset and email states.
- Test access, PWA install/update and offline states.

### 5.3 Component inventory

For each component record file, purpose, consumers, props/variants, styles, theme support, accessibility behaviour and tests. Inspect buttons, links, forms, cards, panels, tabs, menus, badges, alerts, avatars, tables, filters, modals, drawers, confirmations, tooltips, loading/empty/error states, charts, maps, video and diagrams.

Do not create replacements before understanding current consumers.

### 5.4 CSS audit

Search CSS, TSX, inline styles, SVG and chart configuration for hardcoded colours; duplicate variables; repeated spacing/radius/border/shadow values; global selector leakage; `!important`; theme overrides; and non-theme-aware chart/SVG colours. Trace imports and runtime usage before declaring anything unused.

### 5.5 Domain-specific presentation audit

Document existing meaning and display for skill labels B, BB, BBB, A, AA, AAA, AAAA; assessment scores; rankings; training recurrence; tournament dates/status; weather ratings; map visibility; video controls; and organisation hierarchy/counts.

### Deliverables

Create or update `route-inventory.md`, `component-inventory.md`, `css-audit.md`, `theme-and-preferences.md`, `accessibility-and-test-gaps.md` and `migration-risk-register.md` under an agreed documentation directory.

### AI prompt

> Perform a no-change audit of the entire BVBH frontend and relevant API. Build a route inventory from the actual router, including nested routes, guards, roles, ownership and public/authenticated access. Inventory shared components and important UI states. Trace stylesheet imports and selector ownership. Find hardcoded colours in CSS, TSX, inline styles, SVG and chart configuration. Inspect maps, weather, assessment grids, rankings, calendars, video and organisation hierarchy. Identify test gaps and privacy-sensitive surfaces. Do not delete or refactor anything. Provide evidence with file paths and line references, then recommend an ordered migration and risk register.

## 6. Phase 2 — Design specification and prototypes

### Token layers

- **Primitive:** raw palette values (sand, ocean/navy, neutrals, accents, status scales).
- **Semantic:** purpose-based variables such as background, surface, raised surface, primary/secondary text, border, primary action, focus, success, warning, danger and info.
- **Component:** only stable local contracts such as sidebar width or table row height; avoid tokenising every element.

Define typography, line heights, content widths, gutters, spacing, control heights, touch targets, borders, radii, elevation, breakpoints, motion and z-index conventions. Follow naming conventions already in the repository.

### Component states

Define default, hover, focus-visible, active, selected, disabled, loading, invalid, success and read-only states as applicable. All states must be perceivable without colour alone and must work in both themes.

### Prototype set

Create desktop and mobile prototypes in Day and Night for:

1. Home/dashboard.
2. Assessment score grid.
3. Long form with validation.
4. Public profile with media.
5. Organisation directory/tree.
6. Calendar/schedule.
7. Appearance settings.
8. Mobile navigation/drawer.

### Review checklist

Check hierarchy, readability, primary/secondary action distinction, data density, consistency, Night-mode depth, interaction states, contrast, narrow layouts and brand continuity.

### AI prompt

> Based on the audit, produce the BVBH Ocean Performance design specification. Define primitive and semantic Day/Night tokens, typography, spacing, layout, breakpoints, radii, borders, elevation, focus and interaction states. Prototype Home, assessment score entry, a complex form, public profile, organisation directory, calendar, appearance settings and mobile navigation in both themes and desktop/mobile sizes. Retain the existing logo and Inter. Avoid decorative beach imagery, pervasive gradients and novelty animations. Include contrast evidence and list decisions requiring owner approval. Do not migrate production pages yet.

---

# PART B — FOUNDATION AND SHARED UI

## 7. Phase 3 — CSS foundation and tokens

### Sequence

1. Identify global stylesheet entry point and import order.
2. Confirm stylesheet ownership.
3. Consolidate primitive palette definitions.
4. Define semantic Day and Night tokens.
5. Define typography/layout tokens.
6. Establish base body, heading, link, form and focus styles.
7. Migrate shell and representative shared components.
8. Search for remaining primitive-value usage in feature components.
9. Remove obsolete aliases only after all consumers are migrated.

### Architecture requirements

One clear global entry point; clear shell/shared/feature ownership; no broad unintended selectors; no duplicate semantic variables; no pile of one-off overrides; no unnecessary `!important`; no new framework.

For each hardcoded value, identify its semantic purpose, choose the appropriate token, check both themes and interactive states, check status meaning and contrast, then search for similar declarations.

### Tests

Verify tokens in both themes, no missing variables, usable base controls, no layout regressions, no global style leakage, and passing build/lint.

### AI prompt

> Implement the approved CSS foundation in small, reviewable changes. Follow the audited stylesheet ownership map. Establish canonical primitive and semantic Day/Night tokens, then migrate base typography, layout and focus styles. Do not add Bootstrap, Tailwind or another framework. Avoid broad selectors and unnecessary CSS Modules conversion. Map hardcoded values by semantic purpose and verify both themes and states. Remove old styles only after proving there are no consumers. Add focused tests and report the stylesheet structure before and after.

## 8. Phase 4 — Theme preference and resolver

Keep separate:

- Preference: `light`, `dark`, `system`, `automatic`.
- Resolved theme: `day`, `night`.
- Location/time input: only needed for Automatic.

Use one central resolver. Components consume semantic tokens and must not independently calculate the theme.

Automatic mode uses an appropriate existing location and local sunrise/sunset. Handle unavailable data and unusual latitude conditions gracefully. Never hardcode hours or assume a city. Do not request precise location permission solely for theme. Recalculate after date/location changes and app resume. Provide a System fallback.

Persist the raw preference locally and apply it early to avoid flashing. Handle malformed/obsolete values. Support offline startup. If account sync is approved, define local/remote precedence and network-failure behaviour. Prevent accidental preference leakage when switching accounts.

### Test matrix

| Scenario | Expected result |
|---|---|
| Light/Dark selected | Fixed Day/Night regardless of OS |
| System + OS light/dark | Follows OS |
| OS changes in System mode | Theme updates |
| Automatic before sunrise | Night |
| Automatic after sunrise | Day |
| Automatic after sunset | Night |
| Automatic data unavailable | Documented System fallback |
| Offline reload | Stored preference applies |
| App resumes on new date | Automatic recalculates |
| Location changes | Automatic recalculates |
| Invalid stored value | Safe fallback |

### AI prompt

> Implement the central BVBH appearance preference system. Support Light, Dark, System and Automatic. Store the raw preference separately from the resolved Day/Night theme. Use existing location infrastructure where appropriate and calculate local sunrise/sunset; never hardcode hours or assume a city. Do not request precise location permission solely for theme selection. Provide a documented System fallback. Apply the theme early, support offline startup, and recalculate on date/location changes and app resume. Inspect whether a generic account preference endpoint exists before proposing API work. Add tests for the scenario matrix.

## 9. Phase 5 — Shared components

Recommended order:

1. Buttons, icon buttons, links and navigation items.
2. Form controls, field wrappers and validation.
3. Typography and page/section headings.
4. Cards and panels.
5. Badges, alerts and status indicators.
6. Avatars and identity rows.
7. Tabs and segmented controls.
8. Menus, popovers and tooltips.
9. Modals, drawers and confirmations.
10. Tables, compact rows and pagination.
11. Filters and search.
12. Loading, empty, error and success patterns.
13. Metrics and chart containers.

For each component document purpose, props/variants, semantic markup, accessibility, theme/responsive behaviour, states, tests and examples. Avoid universal components with dozens of flags. Keep domain-specific components near their feature.

### AI prompt

> Standardise existing shared BVBH components against the approved design system. Inspect current components and consumers before creating anything. Implement small, clear component contracts with documented variants and states. Do not create universal components with excessive flags or force feature-specific UI into generic abstractions. Verify Day/Night, keyboard, focus, disabled, loading, validation and responsive behaviour. Add component tests and a concise usage guide.

## 10. Phase 6 — Application shell and navigation

**Desktop:** sidebar/collapsed width, logo placement, navigation groups, active state, hover/focus, expand/collapse, notifications, account menu, content offset/width and sticky header.

**Mobile:** header, drawer lifecycle, bottom navigation, safe areas, scroll, touch targets, keyboard overlap, active state and long labels.

Regression: all routes reachable; role visibility preserved; nested active states correct; deep links and browser history work; collapsed preference persists; drawer lifecycle correct; focus managed on open/close.

### AI prompt

> Migrate the BVBH global shell and navigation. Inspect route configuration, `nav-config.ts`, sidebar and mobile navigation before editing. Preserve routes, role visibility, permissions, nested active states, deep links, collapsed groups and browser history. Implement desktop, tablet and mobile layouts in both themes. Check keyboard focus, drawer lifecycle, safe areas and touch targets. Keep the existing logo unchanged. Add navigation regression tests.

---

# PART C — FEATURE MIGRATION

## 11. Standard procedure for every feature batch

1. List all routes and nested views.
2. Record current screenshots and behaviour.
3. Identify existing components/styles.
4. Identify domain rules and permission boundaries.
5. Identify data-heavy and responsive edge cases.
6. Map styles to semantic tokens.
7. Migrate shared components before page styles.
8. Implement Day and Night together.
9. Test all relevant states.
10. Compare screenshots at agreed breakpoints.
11. Run targeted and required full checks.
12. Record exceptions and unresolved issues.
13. Obtain review before the next batch.

A page is not complete because its default desktop state looks correct. Include empty, loading, error, permission-denied, validation and mobile states.

## 12. Phase 7 — Home, locations, weather and Places to Play

**Home:** inspect widget hierarchy, user-specific content, quick actions, activity, empty/loading/API failure states and role variations. Avoid identical-card dashboards.

**Locations/maps:** preserve ownership, current/default/origin semantics, manual selection, privacy, map visibility, geocoding and existing map behaviour. Never expose private locations in pins, previews, shared URLs or public responses.

**Weather:** preserve calculations, thresholds, labels, weights and preferences. Theme presentation only unless a separate issue authorises business-rule changes. Check summary/detail, condition icons, comfort indicators, stale/loading states, sharing and mobile layout.

**Places to Play:** check list/map modes, search, filters, location details, empty/loading/error states and approval flags/visibility.

### AI prompt

> Migrate Home, locations, weather and Places to Play. Enumerate routes and states first. Preserve location ownership/privacy, map visibility, weather calculations/preferences, search/filter behaviour and API contracts. Keep data hierarchy clear. Verify list/map layouts, mobile behaviour, empty/loading/error states and sharing. Do not change business rules. Provide screenshots and targeted test results for both themes.

## 13. Phase 8 — Skills, drills, video and analysis

**Skills:** preserve calculation/source rules; make labels, progress and comparisons understandable without colour alone.

**Drills:** distinguish title, objective, instructions, equipment, difficulty and duration where fields exist; preserve media/diagram relationships; keep list scanning and editing efficient.

**Video/analysis:** preserve playback, aspect ratio, visible controls, upload/progress/error states, annotations and analysis tools. Avoid overlays that obscure content. Keep mobile controls touch-friendly.

### AI prompt

> Migrate skills, drills, video and analysis. Preserve skill calculations, drill content, media relationships, playback, annotations and editing workflows. Keep lists efficient. Do not communicate difficulty or skill level by colour alone. Test video controls, upload states, diagrams, responsive media and keyboard operation in both themes.

## 14. Phase 9 — Training, calendars and tournaments

Preserve distinctions between recurring series and individual occurrences. Check calendar views, date navigation, time zones, event overflow, dense days, selected date, empty states and mobile agenda behaviour. Preserve tournament lists/details, divisions, date/location, registration/participation, status, participants and organiser actions. Do not change date/time or recurrence semantics for visual convenience.

### AI prompt

> Migrate training, scheduling, calendars, tournaments and divisions. Preserve recurrence/occurrence semantics, time zones, date handling, permissions, participant workflows and validation. Keep calendars readable at mobile widths. Test create/edit/cancel flows, filters, empty/error states and both themes. Do not change domain logic.

## 15. Phase 10 — Identity, profiles, organisations and social

Preserve account/profile relationships, merge eligibility, ownership, membership and privacy rules.

**Public profiles/portfolio:** check main image, media/video, skill display, public information, empty portfolio, official versus self-reported records and mobile behaviour.

**Organisation directory/tree:** use compact hierarchy similar to a modern file explorer. Where available, show logo/acronym beside name, member count, group count, expand/collapse and selected state. Do not invent missing counts. Ensure mobile usability.

**Social:** preserve distinct friend request, follow, follower, silence and block semantics.

**Privacy:** private locations never appear on public maps; restricted profile data is not rendered to unauthorised users; group/membership rules remain enforced; media visibility follows existing rules; UI hiding is not a substitute for API authorisation.

### AI prompt

> Migrate identity, player/coach profiles, public profiles, portfolio, organisations, groups and social workflows. Preserve account/profile relationships, merge eligibility, ownership, membership and privacy rules. For organisation rows, use compact hierarchy and show logo/acronym, member count and group count when available. Preserve distinct friend, follow, silence and block semantics. Audit maps and public previews for private-data leakage. Test permissions and responsive behaviour in both themes.

## 16. Phase 11 — Assessments and rankings

Inspect catalogue, definitions, sessions, rosters, score entry, validation, completion, results, visibility and sharing.

Treat score grids as high-risk data-entry interfaces. Check row/column labels, sticky headers, horizontal scrolling, selected/invalid/disabled cells, save state, keyboard navigation and mobile alternative. Do not shrink text excessively; intentional scrolling is acceptable.

Preserve ranking source-of-truth/consolidation behaviour and exact skill labels: B, BB, BBB, A, AA, AAA and AAAA.

### AI prompt

> Migrate assessment definitions, sessions, rosters, score grids, results and ranking views. Preserve scoring/consolidation logic, source-of-truth rules, permissions, visibility and exact skill labels B, BB, BBB, A, AA, AAA and AAAA. Treat score grids as high-risk data-entry interfaces: preserve accuracy, readable labels, keyboard access, selected/invalid states and mobile usability. Do not rely on colour alone. Add tests for calculations, visibility and authorisation.

## 17. Phase 12 — Hire Analysis, billing, admin and authentication

Preserve Hire Analysis request creation, assignment, coach acceptance/rejection, progress and completion. Preserve subscription, invoice and payment-instruction semantics; do not imply an unsupported payment gateway. Admin screens should prioritise clarity, density and safe operation, with explicit confirmation for destructive actions. Keep login, signup, verification, password reset and validation accessible.

### AI prompt

> Migrate Hire Analysis, billing, subscriptions, administration, settings, authentication, contact and diagnostics. Preserve statuses, assignment rules, invoice semantics, authentication, validation and access control. Keep admin/diagnostic screens information-dense and operational. Make destructive actions clear and confirmed. Do not imply unsupported payment capabilities. Test unauthorised access, validation, failure states and both themes.

---

# PART D — QUALITY AND RELEASE

## 18. Phase 13 — Responsive and accessibility verification

Test actual project breakpoints around small/large mobile, tablet portrait/landscape, standard and wide desktop.

Check no unintended overflow; usable table/grid strategy; unclipped dialogs/menus; navigation that does not obscure content; readable forms; media aspect ratio; map controls; sticky elements not covering focus; keyboard not obscuring mobile actions; safe areas.

Accessibility checks: semantic headings/landmarks, accessible names, labels/error associations, visible focus, keyboard-operable navigation/dialogs/tabs, focus management, contrast in both themes, status not conveyed by colour alone, reduced motion, zoom/reflow and meaningful image alternatives.

### AI prompt

> Perform a responsive and accessibility review of the migrated BVBH application. Use actual breakpoints and test representative routes at mobile, tablet and desktop sizes. Check overflow, tables, forms, dialogs, menus, maps, media, safe areas and keyboard overlap. Audit semantic structure, accessible names, labels, focus management, contrast in both themes, reduced motion and text zoom. Fix migration-introduced issues and report pre-existing issues separately with reproduction steps.

## 19. Phase 14 — PWA and Capacitor

**PWA:** verify manifest theme/background colours, icons, launch presentation, install prompt, cached route startup, offline screen/navigation, service-worker update and offline theme preference. Do not change API/weather/asset caching without technical justification.

**Capacitor:** on supported Android/iOS verify status/navigation bars, splash, safe areas, keyboard resize/overlay, drawer/modal positioning, back navigation, app resume, theme persistence and system theme changes.

### AI prompt

> Verify the migrated UI in PWA and Capacitor. Inspect current manifest, service-worker and native configuration before changing them. Check install/launch colours, icons, offline startup, update flow and theme persistence. On Android and iOS, check status/navigation bars, splash, safe areas, keyboard, back navigation and app resume. Preserve current caching behaviour unless a specific defect is demonstrated. Record device/OS versions, steps and results.

## 20. Phase 15 — Regression and visual comparison

Run production build, TypeScript, lint, unit/component, relevant integration/e2e and relevant API tests if API code changed.

Compare screenshots for Home, navigation, complex form, organisation directory, public profile, assessment grid, calendar, weather/map, Hire Analysis and admin. Capture Day/Night at desktop/mobile sizes.

Manual smoke tests:

1. Login/logout.
2. Navigate major route families.
3. Open/close mobile navigation.
4. Change appearance preference.
5. Change OS theme in System mode.
6. Change location in Automatic mode.
7. Refresh offline.
8. Submit valid and invalid forms.
9. Open map and verify privacy.
10. Enter assessment scores.
11. View public profile logged out.
12. Verify role-restricted actions.

### AI prompt

> Run the full BVBH migration regression suite. Compare routes against the original inventory. Run build, type-check, lint, unit/component/integration/e2e and relevant API tests. Capture screenshots in Day and Night at desktop/mobile sizes. Smoke-test authentication, navigation, appearance modes, offline startup, forms, map privacy, assessments and role-restricted actions. Separate pre-existing failures from migration regressions. Do not declare success if critical routes or permission checks fail.

## 21. Phase 16 — Cleanup and documentation

Remove only code proven unused through import/runtime/reference checks. Confirm no obsolete theme overrides, duplicate tokens, unexplained hardcoded palette colours, temporary flags, unused variants, debug-only production UI, duplicate navigation or unnecessary dependencies. Never remove tests or user work.

Update token reference, theme behaviour, component usage, responsive guidance, accessibility notes, PWA/Capacitor notes and known exceptions.

### AI prompt

> Perform evidence-based cleanup and documentation. Compare final code against the original audit. Remove only code proven unused through import, runtime and reference checks. Search for hardcoded colours, duplicate tokens, obsolete overrides and temporary flags. Do not remove tests or user work. Update design token, theme, component, accessibility and PWA/Capacitor documentation. Run the full quality suite after cleanup and report changed/deleted files, test results, screenshots, known issues and deferred work.

---

## 22. Detailed test strategy

**Unit tests:** preference parsing/validation, preference resolution, OS changes, sunrise/sunset boundaries and fallback.

**Component tests:** both themes, interactive states, keyboard, accessible names, focus, disabled/loading/invalid and responsive behaviour.

**Integration tests:** appearance setting updates UI; navigation matches route; forms validate/submit; filters preserve data; dialogs manage focus; maps respect visibility; role-restricted actions stay protected.

**End-to-end journeys:**
1. Visitor opens public pages.
2. User signs in and navigates.
3. User changes appearance.
4. User uses Home/location/weather.
5. User creates/edits training, where supported.
6. User views tournament information.
7. Coach uses assessment.
8. User views public profile.
9. Privileged user uses organisation/admin features.
10. User starts offline and returns online.

Use stable test data and deterministic viewports. Avoid uncontrolled live weather, random content or unstable remote media.

**Security/privacy regression:** hiding a button is not access control; restricted routes remain protected; private locations are not rendered publicly; organisation/group access and account ownership remain enforced; public profile fields follow existing visibility rules.

## 23. Risk register

| Risk | Impact | Mitigation |
|---|---|---|
| Incomplete route inventory | Old design remains on screens | Inventory and reconcile every route |
| CSS cascade regression | Unrelated screens change | Trace imports, small changes, visual tests |
| Theme flash | Poor perceived quality | Apply preference before UI paint; test cold/offline |
| Wrong Automatic location/time | Incorrect switching | Reuse approved location; test boundaries/fallback |
| Remaining hardcoded colours | Inconsistent themes | Search CSS, TSX, SVG and charts |
| Over-generalised components | Complex APIs/regressions | Abstract only repeated patterns |
| Unusable mobile grids | Data-entry errors | Test grids separately; allow intentional scroll |
| Privacy regression | Sensitive data exposed | Preserve server authorisation; add privacy tests |
| PWA/native overlooked | Installed UI inconsistent | Explicit platform acceptance gate |
| Large unreviewable changes | Difficult rollback | Feature batches and focused commits |
| Domain changes mixed in | Product regressions | Keep business logic separate |
| Weak tests | Regressions reach production | Add tests for theme, permissions and workflows |

## 24. Definition of done

- [ ] Ocean Performance direction approved; existing logo unchanged.
- [ ] Day and Night complete and consistent.
- [ ] Every supported route and important state reviewed or explicitly excluded.
- [ ] Light, Dark, System and Automatic work; fallback is predictable.
- [ ] Preference persists offline and does not flash on startup.
- [ ] Business rules, API contracts, permissions and privacy preserved.
- [ ] Desktop, tablet and mobile pass.
- [ ] Keyboard, focus, contrast and reduced motion checked.
- [ ] PWA install/offline/update verified.
- [ ] Capacitor Android/iOS verified where supported.
- [ ] Build, type check, lint and relevant tests pass.
- [ ] Visual regression review complete.
- [ ] Cleanup evidence-based and documentation updated.
- [ ] Known issues and deferred work recorded.

## 25. Final handover report

Include:

**Summary:** outcome, branch, final commit, frontend SHA, API SHA if changed.  
**Scope:** routes reviewed/migrated/excluded and feature families completed.  
**Design system:** token files, resolver, persistence and shared components.  
**Cleanup:** files removed, selectors/tokens consolidated, dependencies changed, remaining duplication.  
**Verification:** build, type check, lint, tests, accessibility, PWA, Capacitor and visual comparisons.  
**Outstanding:** known bugs, accessibility issues, deferred work and risks.  
**Release recommendation:** review/staging/production and required follow-up actions.

## 26. First execution instruction

Do not ask the coding agent to implement the entire plan in one prompt. Start with:

> Read the high-level BVBH UI Design Migration Plan and this Detailed UI Design Migration Execution Plan. Inspect the current frontend and API repositories. Execute Phase 0 and Phase 1 only. Do not modify application code. Verify assumptions against the current repositories, record exact SHAs, preserve user changes, build route/component/CSS/theme/test inventories, and identify inconsistencies between the plans and actual code. Report findings and recommend adjustments before implementation. Do not proceed to visual implementation until the audit has been reviewed and approved.

The migration quality depends on understanding the current application before changing its design foundation.
