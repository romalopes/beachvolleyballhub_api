# Beach Volleyball Hub — Whole-System UI Design Migration Plan

**Status:** Proposed implementation plan; validate against the current repositories before implementation  
**Date:** 16 December 2026  
**Related issue:** https://github.com/romalopes/beachvolleyballhub_api/issues/278  
**Frontend:** https://github.com/romalopes/beachvolleyballhub_frontend  
**API:** https://github.com/romalopes/beachvolleyballhub_api  

---

## 1. Executive summary

This plan describes a whole-application UI design migration for Beach Volleyball Hub (BVBH). The objective is to establish a coherent, professional visual language inspired by beach volleyball, then migrate every relevant page, workflow, shared component, responsive layout and application surface to that system.

The migration should improve consistency and maintainability without rewriting the application or introducing a new CSS framework.

### Agreed design direction: Ocean Performance

- **Day theme:** warm sand, natural light, warm off-white surfaces and restrained sport-inspired accents.
- **Night theme:** deep ocean, calm evening-sky tones and layered dark-blue surfaces, with restrained turquoise or golden accents.
- Both themes use the same component structure, hierarchy, spacing, typography, navigation and interaction patterns.
- Keep the existing BVBH logo and brand symbol unchanged.
- Retain a clean, modern, functional and professional appearance.
- Avoid literal beach illustrations, palm trees, sand textures, pervasive gradients, excessive glow, decorative animations and visual clutter.
- Retain Inter as the default typeface unless a documented prototype demonstrates a clear reason to change it.
- Do not introduce Bootstrap or Tailwind. Audit and improve the existing CSS architecture.

The scope is the **whole application**, not just Home, Sidebar or Weather.

---

## 2. Repository baseline and audit findings

The following is a preliminary baseline from repository inspection on 15 December 2026. It is not a substitute for a fresh checkout, complete local build, browser inspection or exhaustive route-by-route audit. The implementation agent must verify all findings against the current default branches and record the commit SHAs used.

### 2.1 Frontend

The frontend is a React, TypeScript and Vite application. The inspected package included React 19, React Router 7, TypeScript 6, Vite 8, Vitest, Testing Library, Lucide React, `vite-plugin-pwa`, Capacitor 8, Sentry and Dexie.

The inspected tree contained approximately 596 tracked file entries and 161 `.tsx` files under `src/pages/`. These counts are useful for estimating scope but should not be treated as a route count.

Files and areas inspected include:

- `src/main.tsx`
- `src/App.tsx`
- `src/index.css`
- `src/App.css`
- `src/styles/modules/`
- `src/pages/PublicProfileEditPage.css`
- `src/pages/TestAccess.css`
- `src/hire-analysis.css`
- `Sidebar.tsx`
- `MobileBottomNav.tsx`
- `nav-config.ts`
- `vite.config.ts`

Initial observations:

- `src/main.tsx` imports the global stylesheet, mounts the application, registers the PWA service worker and initialises Capacitor.
- `src/App.tsx` defines application routes and imports `App.css` and `hire-analysis.css`.
- `src/index.css` contains primitive colour scales, semantic aliases, typography and base/reset styles.
- `src/App.css` contains application shell, sidebar, mobile header and page layout styling.
- Existing CSS files and modules may have overlapping responsibilities. Trace imports and selector usage before changing or deleting anything.
- Some feature styles use hardcoded slate, blue or white values rather than semantic tokens.
- `vite.config.ts` contains PWA manifest and caching configuration that must be considered as part of the visual migration.
- No Bootstrap or Tailwind dependency was identified in the inspected package.
- CSS Modules are not an established application-wide convention. Do not introduce them wholesale without evidence.

### 2.2 Existing design tokens

The existing stylesheet includes primitive scales such as sand, charcoal, slate, amber, orange, green, teal, blue, red, sky, lime and purple, plus semantic aliases such as:

- `--text-primary`
- `--text-secondary`
- `--bg-primary`
- `--bg-secondary`
- `--border`

It also includes radius and shadow values and uses Inter.

This is a useful starting point, but the agent must verify the current implementation and determine whether the existing tokens adequately support a complete Day/Night theme system. Do not assume an earlier proposal or issue comment accurately describes the current `main` branch.

### 2.3 Theme preference and API

The inspected API has account-scoped preferences for notifications and weather advice, including:

- `app/models/notification_preference.rb`
- `app/models/weather_advisor_preference.rb`
- `app/models/weather_advisor_location_preference.rb`
- `app/controllers/api/v1/notification_preferences_controller.rb`
- `app/controllers/api/v1/weather_advisor_preferences_controller.rb`
- `app/models/account.rb`

The inspection did not establish whether a general account appearance-preference resource already exists. Recheck before proposing API changes.

Do not repurpose notification or weather-specific preferences to store appearance settings. Prefer a frontend-local preference initially. Add account synchronisation only if it is approved and no suitable generic mechanism already exists.

### 2.4 PWA and native application surfaces

The frontend supports PWA and Capacitor. The migration must consider:

- PWA manifest and browser theme colours.
- Install and launch experience.
- Offline startup and preference availability.
- Android and iOS status bars.
- Splash screens and safe areas.
- Native keyboard interactions.
- Application resume and theme recalculation.

Do not change service-worker caching policy unless the audit identifies a concrete need.

---

## 3. Reassess issue #278

Issue #278 and its discussion are useful historical context, not an unquestionable implementation specification. Re-read the issue, its comments and the relevant commit history before implementation. Verify which changes actually reached the current default branch.

### Keep as inspiration

- Warm sand and ocean-inspired colours.
- Navy or blue-black foundations.
- Restrained sunset or warm accents.
- Semantic CSS variables.
- A cohesive sport-oriented visual language.

### Do not adopt without reconsideration

| Earlier proposal | Decision for this migration |
|---|---|
| Replace the existing logo or create a new volleyball logo | Keep the existing logo and brand symbol unchanged. |
| Use Bebas Neue or force uppercase display typography | Retain Inter unless a prototype proves a strong benefit. |
| Add palm-tree, beach-court, wave or sunset illustrations throughout the UI | Avoid decorative beach imagery. Use meaningful interface and domain icons. |
| Apply sand textures broadly | Do not use general background textures. |
| Use gradients, glow and animated effects extensively | Prefer solid, accessible surfaces and restrained effects. |
| Add volleyball bounce, sand burst, wave ripple or glow animations | Avoid decorative motion; respect reduced-motion preferences. |
| Treat Home, Sidebar and Weather as the complete scope | They are only initial examples; the migration covers the whole application. |
| Complete the entire migration in a few hours | Estimate after the full route, component and state audit. |
| Replace the palette without a token migration strategy | Establish semantic tokens and support both themes consistently. |

### Important omissions to address

- Complete Night theme and appearance preferences.
- System preference and automatic sunrise/sunset behaviour.
- Preference persistence, offline operation and optional cross-device synchronisation.
- All routes, workflows, roles and permission states.
- Tables, forms, calendars, charts, maps, video, diagrams and other domain-specific components.
- Public, authenticated and restricted views.
- Organisation, social, identity and privacy workflows.
- PWA and Capacitor surfaces.
- Accessibility, visual regression and functional regression testing.
- Rollout, cleanup and documentation.

---

## 4. Appearance preferences and theme behaviour

Provide four appearance choices:

1. **Light** — always use the Day theme.
2. **Dark** — always use the Night theme.
3. **System** — follow the operating system or browser `prefers-color-scheme` setting.
4. **Automatic** — use local sunrise and sunset to switch between Day and Night.

The recommended default is **Automatic**, subject to product-owner confirmation.

### Behaviour requirements

- Fixed Light and Dark settings always override other signals.
- System responds to operating-system preference changes.
- Automatic uses sunrise/sunset calculations for the relevant local date and location. Do not hardcode clock hours or assume a particular city.
- Reuse the existing selected/default location mechanism where appropriate and permitted.
- Do not request precise location permission solely to choose a theme.
- If location or sunrise/sunset calculation is unavailable, fall back to System and make the behaviour understandable.
- Recalculate when the local date changes, the selected location changes, or the application resumes.
- Persist the **raw preference** (`light`, `dark`, `system`, `automatic`), not just the currently resolved theme (`day` or `night`).
- The preference must work on offline startup.
- Cross-device synchronisation is optional and requires an API audit and explicit approval.
- Public and logged-out pages must have predictable theme behaviour.

### Semantic palette direction

The following describes the intended direction, not final approved colour values.

| Semantic role | Day | Night |
|---|---|---|
| Application background | Warm sand/off-white | Deep ocean blue |
| Primary surface | Warm white | Raised ocean-blue surface |
| Secondary surface | Light sand | Slightly lighter ocean tone |
| Primary text | Deep navy | Warm near-white |
| Secondary text | Muted blue-grey | Soft blue-grey |
| Primary action | Ocean blue | Brighter ocean blue |
| Accent | Restrained sunset/amber | Restrained turquoise or muted gold |
| Border | Warm sand-grey | Blue-grey |
| Focus indicator | High-contrast accessible colour | High-contrast accessible colour |

Status colours must remain semantically distinct from decorative accents. Success, warning, error and informational states must be recognisable in both themes and must not rely on colour alone.

---

## 5. Migration principles

1. Audit before changing.
2. Use one canonical semantic token system.
3. Use one central theme resolver and preference model.
4. Reuse and improve existing components before creating replacements.
5. Abstract only patterns that genuinely recur.
6. Migrate the application shell and shared foundations before feature pages.
7. Cover every route and important state, not just default screenshots.
8. Do not add Bootstrap, Tailwind or another UI framework.
9. Do not convert the entire codebase to CSS Modules without a clear, evidence-based reason.
10. Avoid unrelated business-logic refactoring.
11. Keep changes reviewable and divide work into coherent phases.
12. Test both themes, responsive layouts and important interaction states.
13. Preserve all existing functionality, permissions, privacy rules and offline behaviour.
14. Document intentional exceptions and any deferred work.

---

## 6. Implementation phases

### Phase 0 — Baseline, branch and safety

**Objective:** Establish a reliable starting point and protect existing work.

Tasks:

- Confirm frontend and API repositories, default branches and commit SHAs.
- Check working-tree status and preserve all uncommitted work.
- Review issue #278 and relevant commit history.
- Run existing frontend build, lint and test commands.
- Run relevant API tests if API work is expected.
- Record existing failures separately from migration-introduced failures.
- Capture representative desktop and mobile screenshots in the current theme.
- Document how to test PWA and Capacitor builds.

**AI implementation prompt**

> Inspect the BVBH frontend and API repositories without modifying files. Confirm branch, commit SHA and working-tree status. Review issue #278 and its history, but do not assume its comments describe the current code. Run the existing build, lint and test commands where practical. Record current failures, representative screenshots and the process for testing PWA and Capacitor. Preserve all user changes. Deliver a concise baseline report and recommended next steps.

**Exit criteria:** Baseline report exists; current failures and user changes are documented.

### Phase 1 — Complete frontend and API audit

**Objective:** Understand the whole application before choosing migration boundaries.

Tasks:

- Derive the route inventory from route definitions and nested routing, not from page-file counts.
- Record route guards, layouts, roles, permissions and public/authenticated access.
- Inventory shared components and their states.
- Trace CSS imports, selector ownership and cascade order.
- Find hardcoded colours in CSS, TSX, inline styles, SVGs and chart configuration.
- Inventory current tokens, typography, spacing, radii, shadows and breakpoints.
- Identify logo and other brand assets.
- Inspect theme preference and storage behaviour.
- Check whether a generic account appearance preference exists in the API.
- Inspect tests and identify gaps in visual, accessibility and security regression coverage.
- Identify duplicate, dead or legacy code with evidence.

Audit these route families at minimum:

- Application shell, sidebar, mobile navigation and notifications.
- Home, locations, weather, Places to Play, nearby activity and agenda.
- Skills, drills, video, coaching and analysis.
- Training sessions, templates, plans, series, schedules and calendars.
- Tournaments, divisions and tournament-related forms.
- Players, coaches, profiles, portfolio and media.
- Identity, account settings, profile merge, locations and maps.
- Organisations, groups, members and memberships.
- Discovery, friends, followers, silencing and blocking.
- Assessments, definitions, sessions, rosters, score grids and rankings.
- Hire Analysis workflows.
- Billing, subscriptions and invoices.
- Admin, settings, resource management, contact, logs and diagnostics.
- Login, signup, password recovery, email flows, test access and offline states.

For each route, record loading, empty, error, success, disabled, permission-denied and responsive states where relevant.

**Deliverables:**

- Route and access inventory.
- Shared-component inventory.
- CSS import and ownership map.
- Hardcoded-colour inventory.
- Theme and preference architecture report.
- Test coverage and risk report.
- Evidence-based cleanup candidates.
- Recommended migration order.

**AI implementation prompt**

> Perform a comprehensive audit of the current BVBH frontend and relevant API. Do not change code. Build a route-by-route inventory including guards, roles, layouts and important states. Trace stylesheet imports and selector usage. Find hardcoded colours and duplicate styling. Inspect theme and preference handling, PWA and Capacitor configuration, and existing tests. Do not declare a file or selector unused without checking imports, dynamic references, scripts, documentation and history. Provide evidence with file paths and line references, then recommend a safe migration order.

### Phase 2 — Visual specification and prototypes

**Objective:** Agree the visual language before applying it throughout the product.

Tasks:

- Define Day and Night semantic palettes.
- Define typography, hierarchy, spacing, sizing, breakpoints, radii, borders and shadows.
- Define hover, active, focus, disabled, loading, error, success and selected states.
- Define status colours and accessible contrast requirements.
- Define data presentation patterns for skill levels, scores, rankings, progress, tournaments and assessments.
- Prototype representative screens in both themes:
  - Home/dashboard.
  - Assessment score grid.
  - A complex form.
  - Public profile.
  - Organisation list/tree.
  - Appearance settings.
- Review desktop and mobile variants.
- Confirm accessibility and reduced-motion behaviour.
- Obtain product-owner approval of the visual direction and token values.

**AI implementation prompt**

> Create a visual specification and representative prototypes for the BVBH Ocean Performance design direction. Use the existing logo and Inter typography. Define semantic Day and Night tokens and component states. Prototype Home, an assessment grid, a complex form, a public profile, an organisation directory and appearance settings at desktop and mobile sizes. Avoid decorative beach illustrations, broad textures, pervasive gradients and novelty animations. Do not migrate production pages yet. Report contrast measurements and decisions requiring product-owner approval.

**Exit criteria:** Visual specification and representative prototypes approved.

### Phase 3 — CSS and design-foundation consolidation

**Objective:** Establish a maintainable styling foundation.

Tasks:

- Define canonical primitive tokens and semantic tokens.
- Ensure semantic tokens cover both Day and Night.
- Consolidate global reset, typography, focus and base form styles.
- Resolve overlapping responsibilities between `App.css` and `src/styles/modules/*`.
- Define clear ownership for shell, navigation, page layout and feature styles.
- Ensure feature styles consume semantic tokens rather than hardcoded palette values.
- Remove only selectors proven to be unused.
- Consider CSS cascade layers only if they simplify the existing cascade.
- Use CSS Modules selectively only if the audit demonstrates a real benefit.
- Avoid broad selector leakage.

**AI implementation prompt**

> Implement the approved design-token foundation using the existing CSS architecture. Do not add Bootstrap or Tailwind. Follow the audited stylesheet import map. Establish one source of truth for semantic Day and Night tokens, base typography, focus styles and shared layout primitives. Resolve duplicate ownership carefully. Do not delete styles based only on search results; verify all references and runtime usage. Test existing routes and report every removed or consolidated selector.

### Phase 4 — Theme preference and resolver

**Objective:** Implement reliable appearance selection.

Tasks:

- Define a typed preference: `light | dark | system | automatic`.
- Resolve it centrally to `day | night`.
- Apply the theme early enough to avoid a visible flash.
- Listen for operating-system theme changes in System mode.
- Implement local sunrise/sunset resolution in Automatic mode.
- Reuse existing location services where appropriate.
- Do not request location permission solely for appearance.
- Provide a documented System fallback if Automatic cannot resolve.
- Recalculate on date/location changes and application resume.
- Persist locally for offline startup.
- Add account synchronisation only after approval and API verification.
- Ensure preference changes do not block rendering if an API is unavailable.

**AI implementation prompt**

> Implement one central appearance preference and theme resolver. Support Light, Dark, System and Automatic. Keep the stored preference separate from the currently resolved Day/Night value. Automatic must use local sunrise/sunset based on an appropriate existing location; do not hardcode hours or a city. Do not request precise location permission solely for theme selection. Provide a System fallback and ensure offline startup, date changes, location changes and app resume are handled. Do not repurpose weather or notification preference models. Add focused tests.

### Phase 5 — Shared components and patterns

**Objective:** Make common UI elements consistent.

Audit and improve existing components before creating new ones. Likely patterns include:

- Page shell, page header and section header.
- Buttons and icon buttons.
- Forms, labels, help text and validation.
- Cards and panels.
- Tabs and segmented controls.
- Badges and status indicators.
- Avatars and identity rows.
- Tables, compact directory rows and pagination.
- Filters, search and sorting.
- Empty, loading, error and success states.
- Modals, drawers, menus and confirmations.
- Metrics, charts and data summaries.

Do not force all content into cards. Dense records should remain readable as tables or compact rows; directories should show hierarchy; chronological information may work better as a timeline.

**AI implementation prompt**

> Audit and standardise recurring BVBH components using the approved tokens. Reuse existing components where possible. Create abstractions only where there are multiple genuine consumers. Ensure each component supports both themes, keyboard interaction and all meaningful states. Keep dense data views compact and do not turn every page section into a card. Add component tests and document intentional feature-specific variations.

### Phase 6 — Application shell and navigation

**Objective:** Migrate the global application frame.

Scope:

- Desktop sidebar and collapsed state.
- Navigation groups and active states.
- Mobile header, drawer and bottom navigation.
- Notification badges and menus.
- Page header and content container.
- Footer and application-level status indicators.
- Offline, install and update prompts.
- Test-access gate and other shell-level access states.

Tasks:

- Review `nav-config.ts`, `Sidebar.tsx`, `MobileBottomNav.tsx`, route definitions and guards together.
- Preserve role-based visibility and permissions.
- Preserve deep links and navigation behaviour.
- Keep collapsed groups and other user preferences working.
- Respect mobile safe areas and keyboard behaviour.
- Remove duplicated navigation definitions only when their responsibilities are understood.

**AI implementation prompt**

> Migrate the BVBH application shell to the approved design system. Inspect route guards and navigation configuration before changing anything. Preserve all routes, role visibility, permissions, deep links, collapsed navigation behaviour and mobile interactions. Support desktop, tablet and mobile in both themes. Test keyboard navigation, safe areas and responsive layouts. Do not replace the existing logo.

### Phase 7 — Home, locations, weather and discovery

**Objective:** Migrate the primary landing and place-discovery experience.

Scope:

- Home/dashboard.
- Location selection and display.
- Weather advisor and weather details.
- Places to Play.
- Nearby activity and discovery.
- Agenda and relevant summaries.

Preserve:

- Weather calculations, labels and user-configured weights.
- Location ownership and privacy.
- Map behaviour and authorised location visibility.
- Search, filters, loading and error states.
- Offline behaviour and existing data refresh rules.

Do not change weather semantics or location privacy as part of a visual-only task.

**AI implementation prompt**

> Migrate Home, locations, weather, Places to Play and related discovery views to the approved design system. Preserve all existing calculations, data contracts, filters, map behaviour, privacy controls and offline states. Review empty, loading, error and permission states. Do not introduce new weather or location business rules. Test both themes and responsive layouts.

### Phase 8 — Skills, drills, video and analysis

**Objective:** Migrate coaching and skill-development interfaces.

Scope:

- Skills and skill-level displays.
- Drill lists, details and editors.
- Video viewing and management.
- Analysis views and related media.
- Diagrams, court drawings, annotations and other visual coaching tools.

Preserve:

- Existing video controls and media behaviour.
- Diagram and court-drawing functionality.
- Search, filters and difficulty information.
- Clear hierarchy between instructions, media and coaching notes.
- Accessible labels and controls.

Difficulty and skill levels must not be communicated through colour alone.

**AI implementation prompt**

> Migrate skills, drills, video and analysis interfaces. Preserve all media, court diagrams, annotations, editing and coaching workflows. Apply the shared design system without reducing information density or changing domain behaviour. Ensure difficulty and skill levels remain understandable without colour. Test both themes, responsive media layouts and keyboard controls.

### Phase 9 — Training, calendars and tournaments

**Objective:** Migrate planning and event workflows.

Scope:

- Training sessions.
- Templates, plans and series.
- Recurrence and scheduling.
- Calendars and agenda views.
- Tournaments and divisions.
- Tournament forms and participant views.
- My Tournaments and related navigation.

Preserve:

- Recurrence and occurrence semantics.
- Time zones and date handling.
- Participant and organiser permissions.
- Filters, sorting and pagination.
- Responsive calendar and dense schedule views.
- Existing validation and submission behaviour.

**AI implementation prompt**

> Migrate training, scheduling, calendar, tournament and division workflows to the approved design system. Preserve recurrence rules, occurrence handling, dates, time zones, permissions, participants, filters and validation. Do not simplify away existing workflow steps. Ensure dense schedule views remain usable on mobile and test all relevant states in both themes.

### Phase 10 — Identity, profiles, organisations and social

**Objective:** Migrate account and community experiences without weakening privacy.

Scope:

- Account and identity settings.
- Player and coach profiles.
- Profile merge workflows.
- Public profiles and portfolio.
- Organisation hierarchy and directory.
- Groups and memberships.
- Locations and maps.
- Discovery, friends, followers, silencing and blocking.

Preserve:

- Account ownership and profile relationships.
- Profile visibility and public-profile behaviour.
- Organisation membership requirements.
- Group access rules.
- Official versus self-reported portfolio history.
- Location privacy and map visibility.
- Friend and follower semantics, including silencing and blocking.

Do not leak private locations or profile information in map markers, previews, search results or shared links.

**AI implementation prompt**

> Migrate identity, profiles, organisations, groups and social features. Preserve account ownership, profile relationships, merge rules, public-profile behaviour, organisation membership requirements, group permissions and social interaction semantics. Keep official and self-reported records distinguishable. Audit every map, preview and public response for location and profile privacy. Test role and ownership boundaries as well as both themes.

### Phase 11 — Assessments, rankings and sharing

**Objective:** Migrate assessment and performance-data interfaces.

Scope:

- Assessment catalogue and definitions.
- Assessment sessions and rosters.
- Score grids and input workflows.
- Ranking consolidation and ranking details.
- Assessment visibility and sharing.

Preserve:

- Existing assessment and ranking rules.
- Skill-level labels: B, BB, BBB, A, AA, AAA and AAAA.
- Internal, public and unlisted visibility semantics.
- Coach, curator and administrator permissions.
- Dense score-grid usability and responsive behaviour.

Do not use colour as the only indicator of level, score or status.

**AI implementation prompt**

> Migrate assessment definitions, sessions, rosters, score grids, ranking views and sharing workflows. Preserve all calculation rules, skill labels, permissions and visibility settings. Make dense score entry practical on desktop and mobile. Ensure levels and statuses remain understandable without colour. Add tests for visibility and permission boundaries.

### Phase 12 — Hire Analysis, billing, administration and authentication

**Objective:** Complete the migration across operational and account workflows.

Scope:

- Hire Analysis request and assignment workflows.
- Pricing and invoice views.
- Subscription and billing screens.
- Administrative tables and controls.
- Resource management.
- Settings, contact, logs and diagnostics.
- Login, signup, password recovery and email-related screens.
- Test-access and offline experiences.

Preserve:

- Request status transitions and assignment permissions.
- Pricing and invoice semantics.
- Authentication and account-security behaviour.
- Administrative access controls.
- Sensitive-data boundaries.
- Form validation and confirmation steps.

Do not redesign diagnostics as marketing cards or expose sensitive information through visual summaries.

**AI implementation prompt**

> Migrate Hire Analysis, billing, subscription, administration, settings, authentication and operational screens. Preserve every workflow, permission, status transition, validation rule and sensitive-data boundary. Keep diagnostic and administrative interfaces information-dense and functional. Test unauthorised access, error states and form submissions in both themes.

### Phase 13 — Responsive, accessibility, PWA and Capacitor verification

**Objective:** Ensure the design works across all supported environments.

Tasks:

- Verify desktop, tablet and mobile breakpoints.
- Check keyboard access, focus order and visible focus indicators.
- Check labels, accessible names, headings and landmarks.
- Measure contrast in both themes.
- Respect reduced-motion preferences.
- Check text zoom and content reflow.
- Check touch targets and safe areas.
- Verify PWA install, update and offline behaviour.
- Verify Capacitor status bar, keyboard, navigation, splash and resume behaviour.
- Check maps, charts, videos, diagrams and third-party widgets.
- Test theme persistence across refresh, login/logout, offline startup and app resume.

**AI implementation prompt**

> Perform a cross-platform accessibility and responsive audit of the migrated BVBH UI. Test both themes at desktop, tablet and mobile sizes. Check keyboard navigation, focus, labels, landmarks, contrast, reduced motion, zoom, touch targets and safe areas. Verify PWA install/update/offline behaviour and Capacitor status bar, keyboard, splash and resume handling. Test theme persistence across refresh and authentication transitions. Fix migration regressions and report remaining limitations.

### Phase 14 — Cleanup, regression, documentation and handover

**Objective:** Remove migration debris and prove the result is complete.

Tasks:

- Compare the final implementation with the Phase 1 route and component inventory.
- Confirm every route and important state has been migrated or explicitly excluded.
- Remove proven-unused CSS, selectors, components, backup files and temporary flags.
- Remove obsolete token aliases only after all consumers are migrated.
- Search for remaining hardcoded styling.
- Confirm there is one canonical semantic token system, one resolver and one preference path.
- Run frontend build, lint and tests.
- Run relevant API tests if API changes were made.
- Review bundle size and dependency changes.
- Capture final screenshots in both themes at representative breakpoints.
- Document theme behaviour, tokens, component conventions and known exceptions.
- List outstanding issues and deferred work.

**AI implementation prompt**

> Complete the BVBH UI migration audit and cleanup. Compare the final application against the original route, component, state and stylesheet inventories. Remove only code proven to be unused. Search for hardcoded colours and duplicate theme logic. Confirm a single semantic token system and preference resolver. Run build, lint, frontend tests and relevant API tests. Capture final desktop and mobile screenshots in both themes. Document changes, regressions, exceptions and deferred work. Do not claim completion while critical routes or states remain unmigrated.

---

## 7. Cleanup candidates and safeguards

These are candidates for investigation, not instructions to delete files.

| Candidate | Investigation required |
|---|---|
| `src/App.css` and `src/styles/modules/*` | Trace imports, selector overlap and cascade ownership before consolidating. |
| Primitive palette and semantic aliases | Identify consumers and classify which values should remain primitives versus semantic tokens. |
| `PublicProfileEditPage.css` | Check hardcoded slate, blue and white values; map to semantic tokens. |
| `TestAccess.css` | Determine whether its separate dark palette is intentional or should use the application theme. |
| `hire-analysis.css` | Inspect global import and selector leakage; scope styles where justified. |
| PWA manifest colours in `vite.config.ts` | Verify supported dynamic or stable fallback behaviour across install and launch. |
| Inline colours in TSX, SVG and charts | Replace with semantic tokens or theme-aware configuration where appropriate. |
| Duplicate components | Map all consumers and behavioural differences before merging. |
| Backup, debug and test files | Check imports, scripts, documentation and history before removal. |
| Large route composition in `App.tsx` | Split only if it improves maintainability without changing routing behaviour. |
| Navigation definitions | Compare route guards, `nav-config.ts` and rendered navigation before removing duplication. |

### Cleanup rules

- Fix duplication at its source.
- Do not create generic abstractions for one-off cases.
- Do not delete tests as part of cleanup.
- Do not mix unrelated business-logic refactoring into visual changes.
- Do not change API response contracts merely to simplify styling.
- Document intentional parallel implementations and the reason they remain.

---

## 8. API changes — conditional and minimal

The migration should be primarily frontend work.

Before changing the API:

1. Recheck whether a generic account appearance preference already exists.
2. Do not repurpose weather or notification preference models.
3. If cross-device synchronisation is approved and no suitable mechanism exists, propose a minimal account-scoped preference resource.
4. Validate allowed values server-side.
5. Keep the resolved Day/Night theme as a client-side calculation.
6. Ensure local preference works if the API is unavailable.
7. Add model, controller, authentication and migration rollback tests as appropriate.
8. Do not store precise location solely for theme selection.
9. Keep unrelated Rails business logic out of this migration.

Any Rails changes should be proposed separately and approved before implementation.

---

## 9. Acceptance criteria

### Visual consistency

- Every supported route and important state is migrated or has a documented exclusion.
- Day and Night themes are complete.
- Both themes use the same component hierarchy, typography, spacing and interaction patterns.
- Existing logo and brand symbol remain unchanged.
- No decorative clutter or inaccessible visual effects are introduced.
- Status colours retain clear meaning.

### Appearance behaviour

- Light and Dark are fixed choices.
- System follows the operating-system preference.
- Automatic uses local sunrise/sunset.
- Automatic fallback is documented and predictable.
- Theme is applied without a distracting flash.
- Offline startup works.
- Optional account synchronisation never blocks the UI.

### Functionality and privacy

- Routes, workflows, forms, filters, sorting, tabs, calendars, dialogs, maps, charts and media continue to work.
- Authentication, roles, ownership and membership permissions are preserved.
- Location and profile privacy are preserved.
- Assessment, skill, tournament and training business rules are unchanged.
- PWA and Capacitor behaviour remains functional.

### Accessibility and responsive behaviour

- Contrast is acceptable in both themes.
- Keyboard focus and accessible names are present.
- Reduced-motion preferences are respected.
- Desktop, tablet and mobile layouts work.
- No critical overflow, clipping or inaccessible controls remain.
- Touch targets and safe areas are suitable.

### Maintainability and quality

- One canonical semantic token system exists.
- One central theme resolver and preference path exist.
- No unnecessary UI framework has been added.
- Shared components are genuinely reusable.
- Cleanup is evidence-based.
- Documentation is updated.
- Build, lint and relevant tests pass; pre-existing failures are clearly separated.
- No critical functional, privacy or accessibility regressions remain.

---

## 10. Phase reporting and working agreement

After each phase, the implementation agent should report:

- What was inspected.
- What changed and what did not change.
- Files added, modified and deleted.
- Duplication or obsolete code removed, with evidence.
- Tests run and results.
- Screenshots or visual evidence.
- Risks, regressions and unresolved questions.
- Acceptance criteria met or not met.
- Deviations from this plan and why they were necessary.

Recommended working sequence:

1. Work on a dedicated branch.
2. Complete Phase 0 and Phase 1 before making design changes.
3. Present the architecture recommendation and audit findings.
4. Complete Phase 2 and obtain visual approval.
5. Implement tokens and the theme resolver once.
6. Migrate the shell and shared components.
7. Migrate page families in manageable batches.
8. Run targeted tests after each batch and full regression tests at the end.
9. Keep business-logic changes separate.
10. Do not mark a phase complete while critical regressions remain.

---

## 11. Final implementation guidance

This document is a proposed plan, not an instruction to follow blindly. The coding agent must inspect the current repositories, verify the assumptions, identify inconsistencies and duplication, and recommend adjustments supported by evidence.

The goal is a coherent BVBH experience across **all pages, workflows, components, states, responsive layouts, PWA and Capacitor surfaces**. Preserve the existing logo, functionality, privacy, permissions, accessibility and offline behaviour.

Prefer improving the existing CSS architecture over introducing a framework or rewriting the frontend. The final product should feel like a professional beach-volleyball coaching, performance and community platform: warm and energetic in Day mode, calm and focused in Night mode, and consistent throughout.
