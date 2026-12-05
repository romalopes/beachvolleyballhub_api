# Beach Volleyball Hub — Unnecessary Duplications Report

*Generated: 2025-04-12 | Project: `beachvolleyballhub` (React + TypeScript + Vite)*

---

## Executive Summary

This report identifies unnecessary duplications in the Beach Volleyball Hub frontend codebase across six key areas. The project uses a centralized CSS architecture (`src/App.css` — ~19K lines) with CSS custom properties defined in `src/index.css`, but significant hardcoded values, duplicated component patterns, and inconsistent responsive strategies remain.

**Key Metrics:**
- **193 React components** (`src/components/**/*.tsx`)
- **152 page components** (`src/pages/**/*.tsx`)
- **1 main stylesheet** (`src/App.css`: ~19,179 lines)
- **1 base stylesheet** (`src/index.css`: 374 lines)
- **~72 test files** (Vitest + Testing Library)
- **Playwright** used only for weather-share image rendering, not visual regression

---

## 1. Every Existing Colour Variable and Hardcoded Colour

### 1.1 Defined CSS Custom Properties (in `src/index.css`)

| Category | Variables | Count |
|----------|-----------|-------|
| **Sand (neutral warm)** | `--sand-50`, `--sand-100`, `--sand-200`, `--sand-300`, `--sand-400` | 5 |
| **Charcoal (dark)** | `--charcoal`, `--charcoal-light`, `--ink` | 3 |
| **Slate (cool gray)** | `--slate-500`, `--slate-400`, `--slate-300` | 3 |
| **Amber (brand primary)** | `--amber-500`, `--amber-600`, `--amber-100`, `--amber-50`, `--amber-400`, `--amber-700` | 6 |
| **Teal (secondary)** | `--teal-600`, `--teal-500`, `--teal-100`, `--teal-50` | 4 |
| **Blue (info/links)** | `--blue-50`, `--blue-500`, `--blue-600`, `--blue-700`, `--blue-100` | 5 |
| **Green (success)** | `--green-500`, `--green-600`, `--green-700`, `--green-100` | 4 |
| **Red (danger)** | `--red-500`, `--red-600`, `--red-700`, `--red-100` | 4 |
| **White** | `--white` | 1 |
| **Semantic aliases** | `--border`, `--border-light`, `--border-dark`, `--text-primary`, `--text-secondary`, `--text-muted`, `--bg-primary`, `--bg-secondary`, `--bg-tertiary` | 9 |
| **Layout** | `--radius-sm`, `--radius-md`, `--radius-lg`, `--radius-xl`, `--shadow-sm`, `--shadow-md`, `--shadow-lg`, `--transition`, `--sidebar-width`, `--sidebar-collapsed-width`, `--header-height` | 12 |

**Total defined: 56 colour/design tokens**

---

### 1.2 Hardcoded Colours in `src/App.css` (Violations)

**Found 100+ instances of hardcoded hex/rgb values** that should use the defined tokens. Categories:

#### A. Direct hex colours used instead of tokens
```css
/* Examples from App.css */
color: #475569;           /* Should be var(--slate-500) or var(--text-secondary) */
color: #64748b;           /* Should be var(--slate-400) or var(--text-muted) */
color: #1e293b;           /* Should be var(--charcoal) */
color: #b45309;           /* Should be var(--amber-600) */
color: #d97706;           /* Should be var(--amber-500) */
color: #0f766e;           /* Should be var(--teal-600) */
color: #2563eb;           /* Should be var(--blue-600) */
color: #16a34a;           /* Should be var(--green-600) */
color: #ef4444;           /* Should be var(--red-500) */
background: #fef2f2;      /* Should be var(--red-100) */
background: #e8f5e9;      /* Should be var(--green-100) */
background: #fdecea;      /* Should be var(--red-100) */
border-color: #fecaca;    /* Should be var(--red-300) */
box-shadow: 0 4px 16px rgb(28 35 42 / 6%);  /* Should use --shadow-* */
box-shadow: 0 0.5rem 1rem rgb(0 0 0 / 12%); /* Should use --shadow-* */
```

#### B. Hardcoded rgba() values for shadows/overlays
```css
/* Line 4421, 11730, 14231, etc. */
box-shadow: 0 4px 16px rgb(28 35 42 / 6%);
box-shadow: 0 0.5rem 1rem rgb(0 0 0 / 12%);
box-shadow: 0 1px 2px rgb(0 0 0 / 4%);
```
**Should use:** `var(--shadow-sm)`, `var(--shadow-md)`, `var(--shadow-lg)`

#### C. Weather/Library Hero sections with inline custom properties
```css
/* Lines 15050-15180: library-hero variants define their own --hero-* properties */
.library-hero {
  --hero-border: #ead9bb;
  --hero-glow: rgba(91, 66, 28, 0.08);
  --hero-chip-border: rgba(133, 89, 18, 0.12);
  --hero-chip-text: #725b35;
  --hero-copy-text: #615b50;
  --hero-shadow: rgba(154, 94, 7, 0.2);
}
.library-hero--groups { /* completely different palette */ }
.library-hero--skills { /* completely different palette */ }
.library-hero--settings { /* completely different palette */ }
.library-hero--locations { /* completely different palette */ }
```
**Issue:** 5 variant-specific palettes defined inline instead of extending the global token system.

#### D. Weather share report page (lines 16200-17000)
```css
/* Dozens of hardcoded blues, grays, whites */
background: #0066cc;
background: #f1f5f9;
color: #1e293b;

---

## 2. Components That Already Share Styles

### 2.1 Well-Shared Patterns (Good)

| Pattern | Shared By | CSS Selector |
|---------|-----------|--------------|
| **Card base** | Home sections, video cards, analysis cards, tournament cards | `.card`, `.home-section-card`, `.video-card`, `.analysis-library-card`, `.tournament-card` |
| **Filter form** | Tournament filters, training filters, drill filters | `.filter-form` + `.form-group` |
| **Admin form sections** | Training editor, drill editor, discipline/skill forms | `.admin-form .training-editor-section` |
| **Sidebar navigation** | All sidebar links, group toggles | `.sidebar-link`, `.sidebar-group-toggle` |
| **Button variants** | Primary, danger, ghost, teal | `.admin-btn`, `.admin-btn-danger`, `.filter-btn` |
| **Table/row hover** | Training sessions, people, drills, rankings | `.training-item:hover`, `.people-row:hover`, `.session-row:hover` |
| **Tag/badge system** | Difficulty, status, join policy, tournament relationship | `.tag`, `.difficulty`, `.organisation-join-policy`, `.tournament-relationship-*` |
| **Calendar events** | Home agenda, training calendar, tournament calendar | `.calendar-event`, `.home-agenda-item`, `.training-calendar-event` |
| **Empty states** | Multiple list pages | `.empty-state` |
| **Section labels** | Eyebrow headers across pages | `.section-label`, `.home-agenda-eyebrow` |
| **Page header** | All detail/list pages | `.page-header`, `.page-header--with-actions` |
| **Detail header** | Drill, skill, location, tournament, analysis detail | `.detail-header` |
| **Related item rows** | Organisation tree, location lists, drill lists | `.related-item` |
| **Grid utilities** | Identity grid, player detail grid, home sections | `.identity-grid`, `.player-detail-grid`, `.grid` |

### 2.2 Component Style Sharing Matrix

| Component Group | Shared Base Class | Variants | Custom Overrides |
|-----------------|-------------------|----------|------------------|
| **Cards** | `.card` | `.home-section-card`, `.video-card`, `.settings-card`, `.analysis-library-card`, `.plan-card`, `.analysis-request-card` | 6 variants, mostly hover shadow |
| **Forms** | `.filter-form` | `.tournament-filter-form`, training filter, drill filter | Field layout only |
| **Admin Forms** | `.admin-form` | `.training-editor-section`, drill definition sections | Section heading styling |
| **Tables/Lists** | `.related-item` | `.training-item`, `.schedule-item`, `.people-row`, `.session-row`, `.ranking-consolidation-row` | Column layout |
| **Badges** | `.tag` | `.tag-primary`, `.tag-teal`, `.difficulty.*`, `.organisation-join-policy-*`, `.tournament-relationship-*` | Colour only |
| **Calendar** | `.calendar-event` | `.home-agenda-item`, `.training-calendar-event`, `.tournament-calendar-event` | Border-left colour |

---

## 3. Components with Independent CSS

### 3.1 Components Using Separate CSS Files

| Component | CSS File | Lines | Duplication |
|-----------|----------|-------|-------------|
| **Weather Share Report** | Inline in `App.css` (lines 16200-17000) | ~800 | Own colour palette, own spacing, own breakpoints |
| **Library Hero** | Inline in `App.css` (lines 15050-15200) | ~150 | 5 variant palettes defined inline |
| **Hire Analysis** | `src/hire-analysis.css` | ~800 | Complete separate design system |
| **Drill Definition Builder** | Inline in `App.css` (lines 4700-6500) | ~1800 | Court setup, step builder, entity catalog styles |
| **Assessment Components** | Inline in `App.css` (lines 11800-14000) | ~2200 | Spreadsheet grid, session ranking, roster styles |
| **Tournament Detail** | Inline in `App.css` (lines 10200-11600) | ~1400 | Calendar, divisions, brackets, badges |
| **Organisation Tree** | Inline in `App.css` (lines 8800-9100) | ~300 | Node rows, status badges, hierarchy lines |

### 3.2 Components Using Inline Styles / Style Props

| Component | Pattern | Count |
|-----------|---------|-------|
| `InteractiveCourt.tsx` | `style={{...}}` for court dimensions | ~15 |
| `CourtSetup.tsx` | `style={{...}}` for drag positions | ~10 |
| `StepBuilder.tsx` | `style={{...}}` for step positioning | ~8 |
| `EntityCatalog.tsx` | `style={{...}}` for drag previews | ~5 |
| `DrillViewer.tsx` | `style={{...}}` for animation | ~12 |
| `MovementArrow.tsx` | SVG inline styles | ~6 |
| `TextAnnotation.tsx` | `style={{...}}` for positioning | ~8 |
| `Ball.tsx` | `style={{...}}` for physics | ~4 |

**Total inline style usage: ~68 instances** — should be CSS classes.

---

### 3.3 CSS Architecture Issue: Single Monolithic App.css

**Current state:** All component styles (except `hire-analysis.css` and `index.css`) live in **one 19,179-line file**.

**Problems:**
1. **No code splitting** — every page loads all styles
2. **No ownership** — hard to know which component owns which rules
3. **Duplicate selectors** — `.card:hover` defined 6+ times for different card types
4. **No tree-shaking** — unused styles ship to production
5. **Merge conflicts** — high chance in team environment
color: #64748b;
border-color: #cbd5e1;

---

## 4. Pages That Need Individual Redesigns

### 4.1 Pages with Unique/Inconsistent Design Language

| Page | File | Issues | Priority |
|------|------|--------|----------|
| **Weather Share Report** | `WeatherShareReportPage.tsx` | Separate blue/gray palette, own breakpoints (480px, 640px), own button styles, own card styles | **Critical** |
| **Hire Analysis** | `HireAnalysisPage.tsx` | Separate CSS file, separate tokens, separate component library | **Critical** |
| **Library Hero variants** | Used in 6+ pages | 5 different inline palettes, no token consistency | **High** |
| **Drill Definition Builder** | `DrillDefinitionBuilder.tsx` | Massive inline styles, court canvas, step builder, entity catalog all custom | **High** |
| **Assessment Session Detail** | `AssessmentSessionDetail.tsx` | Spreadsheet grid, ranking table, roster — all custom table styles | **High** |
| **Tournament Detail** | `TournamentDetail.tsx` | Calendar, divisions, brackets, publication badges — custom throughout | **Medium** |
| **Organisation Tree** | `OrganisationTreeNode.tsx` | Custom hierarchy lines, status badges, drag-drop styles | **Medium** |
| **Training Calendar** | `Training.tsx` | Shares calendar base but custom event rendering | **Medium** |
| **Analysis Library** | `AnalysisListPage.tsx` | Custom card grid, filter bar, hero section | **Medium** |

### 4.2 Pages Using Consistent Patterns (Good — No Redesign Needed)

| Page | Pattern Used |
|------|--------------|
| **Home** | `.home-hero`, `.home-section-card`, `.home-stats`, `.home-agenda` |
| **Drill Detail** | `.detail-header`, `.detail-section`, `.card`, `.training-drill` |
| **Skill Detail** | `.detail-header`, `.detail-section`, `.video-grid`, `.card` |
| **Location Detail** | `.detail-header`, `.location-details-grid`, `.location-map-frame` |
| **Tournament List** | `.filter-form`, `.grid`, `.card`, `.tournament-card` |
| **Settings pages** | `.admin-form`, `.filter-form`, `.settings-card`, `.resource-table` |
| **Authentication** | `.auth-form`, `.auth-field`, `.admin-btn` |
| **Profile/Coach Detail** | `.detail-header`, `.identity-grid`, `.detail-section` |

### 4.3 Redesign Priority Matrix

| Priority | Pages | Effort | Reason |
|----------|-------|--------|--------|
| **P0 — Critical** | Weather Share, Hire Analysis | 2-3 weeks each | Separate design systems, no token usage |
| **P1 — High** | Drill Builder, Assessment Detail | 1-2 weeks each | Massive inline styles, custom components |
| **P2 — Medium** | Tournament Detail, Org Tree, Analysis Library | 1 week each | Custom but could use shared patterns |
| **P3 — Low** | Training Calendar, Mobile nav edge cases | Few days | Minor inconsistencies only |

---

## 5. Mobile and Desktop Differences

### 5.1 Responsive Breakpoints Used

| Breakpoint | Used In | Count |
|------------|---------|-------|
| `max-width: 900px` | Sidebar drawer, main layout, org toolbar, detail pages, notifications | **12** |
| `max-width: 768px` | App footer | 1 |
| `max-width: 720px` | Filter forms (tournament, training), analysis library search | 4 |
| `max-width: 640px` | Page header actions, home location search, weather share report | 5 |
| `max-width: 600px` | Home weather grid, location map, drill datetime row | 4 |
| `max-width: 480px` | Weather share report mobile, weather forecast dialog | 2 |
| `max-width: 440px` | Weather forecast metrics, day strip | 1 |
| `min-width: 901px` | Sidebar collapse (desktop only), logo wrap | 2 |

**Total unique breakpoints: 8** — inconsistent, should standardize.

### 5.2 Mobile-Specific Components

| Component | Mobile Only | Desktop Only |
|-----------|-------------|--------------|
| `.mobile-header` | ✅ (fixed, 72px) | ❌ |
| `.mobile-bottom-nav` | ✅ (5-item grid) | ❌ |
| `.sidebar-close-btn--mobile` | ✅ | ❌ |
| `.sidebar-collapse-btn` | ❌ | ✅ (icon rail) |
| `.sidebar-overlay` | ✅ | ❌ |
| `.filter-btn` | Wraps naturally | Single row |
| `.page` | `padding: 2rem 1.5rem` | `padding: 3rem 4rem` |
| `.home-location-content` | 1-col grid | 3-area grid |
| `.weather-box` | 1-col grid | 2-col grid |
| `.weather-forecast-dialog` | Full-screen | 920px centered |

### 5.3 Feature Flag: `VITE_MOBILE_LAYOUT_ENABLED`

```typescript
// App.tsx line 246
featureFlags.mobileLayoutEnabled ? "" : " mobile-layout-disabled"

---

## 6. Existing Tests That Could Detect Visual Regressions

### 6.1 Current Test Infrastructure

| Tool | Purpose | Coverage |
|------|---------|----------|
| **Vitest** | Unit/integration tests | ~72 test files |
| **@testing-library/react** | Component rendering | All component tests |
| **@testing-library/user-event** | Interaction simulation | Form tests, auth tests |
| **Playwright** | **Only in `image-renderer`** for PNG generation | Weather share cards only |
| **Chromatic/Storybook/Percy** | **Not configured** | — |
| **Visual snapshot testing** | **Not configured** | — |

### 6.2 Test Files with Visual Regression Potential

| Test File | What It Tests | Could Extend For Visual |
|-----------|---------------|------------------------|
| `App.test.tsx` | Sidebar collapse, mobile drawer, footer version | Layout snapshots |
| `Signup.test.tsx` | Form states, verification panel | Form visual states |
| `VerifyEmail.test.tsx` | Token verification flow | Success/error states |
| `Login.test.tsx` | Auth form, error states | Form visual states |
| `DrillDetail.test.tsx` | Drill viewer, steps, playback | Viewer visual states |
| `DrillDefinitionPanel.test.tsx` | Visual builder vs JSON mode | Builder visual states |
| `InteractiveCourt.test.tsx` | Court rendering, annotations | Court visual output |
| `UpcomingAgenda.test.tsx` | Agenda items, filters | Agenda visual states |
| `PlacesToPlay.test.tsx` | Location cards, grid | Card visual states |
| `DrillViewer.test.tsx` | Step playback, animations | Animation frames |
| `AssessmentDefinitions.test.tsx` | Editor structure, styled buttons | Editor visual states |
| `PlayerDetail.test.tsx` | Tabs, assessments, roster | Layout visual states |
| `TournamentDetail.test.tsx` | Calendar, divisions, brackets | Complex layout states |
| `AnalysisListPage.test.tsx` | Library cards, filters | Card grid visual states |
| `SettingsDashboard.test.tsx` | Settings cards, navigation | Dashboard visual states |

**Total: 15+ test files** that render full components and could add visual snapshot comparisons.

### 6.3 Missing Visual Regression Capabilities

| Capability | Status | Recommendation |
|------------|--------|----------------|
| **Component storybook** | ❌ Not exist | Add Storybook for component isolation |
| **Chromatic/visual CI** | ❌ Not configured | Add Chromatic or Percy |
| **Playwright E2E visual** | ⚠️ Only image-renderer | Extend to key pages |
| **Snapshot testing (toMatchImageSnapshot)** | ❌ Not used | Add jest-image-snapshot or similar |
| **Design token validation** | ❌ Not exist | Add build-time token usage check |

### 6.4 Test Coverage Gaps for Visual Regression

| Area | Current Tests | Visual Risk |
|------|---------------|-------------|
| **Mobile breakpoints** | App.test.tsx only | High — 8 breakpoints untested visually |
| **Sidebar collapse states** | App.test.tsx (unit only) | Medium — no visual diff |
| **Card hover states** | None | High — 6 card variants |
| **Filter form states** | TournamentFilterForm (unit) | Medium — responsive grid |
| **Theme variants (library-hero)** | None | High — 5 palettes |
| **Weather share report** | None | Critical — separate design system |
| **Hire analysis pages** | None | Critical — separate CSS file |
| **Drill builder canvas** | InteractiveCourt.test.tsx | High — SVG/canvas output |
| **Assessment spreadsheet** | SpreadsheetScoreGrid.test.tsx | High — complex grid |
```

**Behavior:**
- **Enabled:** Mobile header + bottom nav + drawer sidebar (≤900px)
- **Disabled:** Desktop sidebar always visible, no mobile header/nav

**Duplication:** Entire responsive block (lines 2888-3000) duplicates desktop styles with overrides instead of progressive enhancement.

### 5.4 Inconsistent Mobile Patterns

---

## Recommendations Summary

### Immediate (Week 1-2)
1. **Audit hardcoded colours** — Run script to find all `#([0-9a-f]{3,8})` in `App.css` and map to tokens
2. **Standardize breakpoints** — Reduce to 3: mobile (≤640), tablet (≤900), desktop (>900)
3. **Extract hire-analysis.css** — Migrate to token system, delete separate file
4. **Extract weather share styles** — Move to token-based system

### Short-term (Month 1)
5. **Split App.css** — Create component-scoped CSS modules or use CSS-in-JS for ownership
6. **Add Storybook** — Document all shared components (Card, FilterForm, Tag, CalendarEvent, etc.)
7. **Configure Chromatic** — Visual regression on component stories
8. **Add Playwright E2E visual tests** — Critical pages: Home, Drill Detail, Tournament Detail, Settings

### Medium-term (Month 2-3)
9. **Consolidate mobile/desktop patterns** — Progressive enhancement from mobile base
10. **Create design token package** — Shared between frontend/backend if needed
11. **Token usage linter** — CI check that no hardcoded colours exist
12. **Visual regression in PR pipeline** — Block merges on visual diffs

---

## Appendix: Quick Reference — Colour Token Mapping

| Hardcoded | Token | Usage Context |
|-----------|-------|---------------|
| `#1a1a1a` | `--charcoal` | Primary text, headings |
| `#2d2d2d` | `--charcoal-light` | Darker surfaces |
| `#111111` | `--ink` | Highest contrast |
| `#6b6b6b` | `--slate-500` | Secondary text |
| `#8a8a8a` | `--slate-400` | Muted text, icons |
| `#a8a8a8` | `--slate-300` | Disabled, placeholders |
| `#d97706` | `--amber-500` | Primary brand, active states |
| `#b45309` | `--amber-600` | Hover, emphasis |
| `#fef3c7` | `--amber-100` | Light backgrounds |
| `#fffbeb` | `--amber-50` | Lighter backgrounds |
| `#fbbf24` | `--amber-400` | Accents, glows |
| `#92400e` | `--amber-700` | Dark accents |
| `#0f766e` | `--teal-600` | Success, teal variant |
| `#14b8a6` | `--teal-500` | Teal primary |
| `#ccfbf1` | `--teal-100` | Teal light bg |
| `#f0fdfa` | `--teal-50` | Teal lighter bg |
| `#2563eb` | `--blue-600` | Links, info |
| `#1d4ed8` | `--blue-700` | Link hover |
| `#eff6ff` | `--blue-50` | Info light bg |
| `#dbeafe` | `--blue-100` | Info bg |
| `#16a34a` | `--green-600` | Success |
| `#15803d` | `--green-700` | Success dark |
| `#dcfce7` | `--green-100` | Success light bg |
| `#dc2626` | `--red-600` | Danger |
| `#b91c1c` | `--red-700` | Danger dark |
| `#fee2e2` | `--red-100` | Danger light bg |
| `#fdfbf7` | `--sand-50` | Page background |
| `#f7f3ec` | `--sand-100` | Card background |
| `#ede6db` | `--sand-200` | Borders, dividers |
| `#ddd3c4` | `--sand-300` | Primary border |
| `#b8a99a` | `--sand-400` | Darker border |
| `#ffffff` | `--white` | White surfaces |

---

*End of Report*

| Pattern | Desktop | Mobile | Issue |
|---------|---------|--------|-------|
| **Sidebar** | Fixed, collapsible to 76px | Off-canvas drawer, full width | Two completely different implementations |
| **Navigation** | Sidebar links + groups | Bottom nav (5 items) + hamburger | Different IA, different components |
| **Notifications** | Bell in sidebar logo row | Bell in mobile header | Duplicate bell components (line 15608) |
| **Page padding** | 3rem 4rem | 2rem 1.5rem | Hardcoded, not token-based |
| **Typography** | h1: 3.5rem | h1: 2rem | Hardcoded in media query |
```
**Should map to:** `--blue-600`, `--slate-100`, `--charcoal`, `--slate-400`, `--slate-300`

#### E. Hire Analysis page (`src/hire-analysis.css`)
```css
/* Separate CSS file with its own colour definitions */
--primary: #2563eb;
--primary-hover: #1d4ed8;
--danger: #dc2626;
--surface: #ffffff;
--border: #e2e8f0;
```
**Duplication:** Replicates `--blue-600`, `--blue-700`, `--red-600`, `--white`, `--border`

---

### 1.3 Colour Duplication Summary

| Issue | Count | Impact |
|-------|-------|--------|
| Hardcoded hex in App.css | ~80+ | High — prevents theming, inconsistent |
| Hardcoded rgba in shadows | ~15 | Medium — shadow inconsistency |
| Inline custom properties (library-hero) | 5 variants × 6 props = 30 | High — fragments token system |
| Weather share hardcoded palette | ~40 | High — separate design language |
| Hire analysis separate CSS | ~10 | Medium — completely separate system |
| **Total actionable violations** | **~175+** | |