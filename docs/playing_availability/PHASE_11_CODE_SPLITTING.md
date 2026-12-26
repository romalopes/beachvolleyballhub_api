# PHASE 11 — Route-level code-splitting

**Feature:** BVBH SPA bundle (pre-existing debt, listed in PHASE_5 §5.1 / PHASE_7 §7)
**Status:** Complete. Production build succeeds; the main chunk dropped from a ~3.6 MiB single file to **807 KiB**, with 100 route pages split into their own chunks (largest: 190 KiB). Full suite green (1,596 tests / 182 files), `tsc`/ESLint clean.

## 1. Delivered (`src/App.tsx`)

- Every route page import (~100, including the whole `settings/` family and the IDENTITY-277 social pages) became `const Page = lazy(() => import("./pages/…"))`; the JSX route tree is unchanged because the identifiers are unchanged.
- `<Routes>` is wrapped in `<Suspense fallback={<LoadingState />}>` — the established loading component stands in for the brief chunk load. The app shell (providers, guards, Sidebar, Footer, NotificationBell, OfflineStatus) stays eager, so the auth probe and navigation chrome render before any page chunk arrives.
- `PublicProfileRoute` remains a **plain named import** — React.lazy consumes default exports only. It is small; wrapping it via `.then((m) => ({ default: m.PublicProfileRoute }))` was judged not worth the indirection.
- The E2E mocked-API spec (`playing-availability.spec.ts`) runs green against the lazy routes: the `findBy*`-style waits in the existing suite (and Playwright's auto-waiting) already tolerate the Suspense fallback, and `vi.mock("./pages/Home")` in `App.test.tsx` still intercepts the dynamically imported module.

## 2. Effect on the PWA offline shell

`vite-plugin-pwa` precaches `**/*.{js,…}`, so every page chunk is precached — offline behaviour is unchanged in content, only split across files. Total precache actually **shrank** (3,389 KiB / 235 entries vs 3,672 KiB / 31 entries before: the split improved minification and removed duplicated eager code), and every file is far below the 4 MiB workbox ceiling, so the PHASE_5 §5.1 raise stays justified but is no longer near its edge.

## 3. Verification executed

```
npm run test      # 182 files, 1596 tests, all pass (incl. App.test.tsx over lazy routes)
npx tsc -b        # clean
npx eslint src/App.tsx  # clean
npm run build     # ✓ built; index chunk 807,698 B; precache 235 entries (3388.89 KiB)
npx playwright test e2e/playing-availability.spec.ts  # 5 passed (4.8s)
```

Largest chunks after the split: `index` 807 KiB (shell + shared code), `DrillFormPage` 190 KiB, `Account` 48 KiB, `Identity` 45 KiB — pages the user actually visits load a few tens of KiB each.

## 4. Files

Changed: `src/App.tsx` only.

## 5. Post-delivery defect (user-caught): global stylesheets dropped

**Report:** "The interface is all broken" — the app rendered with its full DOM but no styling (sidebar, footer and every page unstyled).

**Root cause:** the mechanical import→`lazy()` conversion **swallowed the two global stylesheet imports** at the end of the pages block — `import "./App.css"` and `import "./hire-analysis.css"` — so the app shipped without its base stylesheet. Nothing in the automated safety net could catch it: `tsc` and ESLint see a clean removal, `vite build` succeeds (it simply emits less CSS), and jsdom tests never assert stylesheets. Component-scoped CSS (e.g. `playing-availability.css`) was unaffected because those imports live in their components.

**Fix:** both imports restored in `App.tsx` (with a comment explaining why they must never be dropped again). Verified: the production build now emits the full `index-*.css` (394 KiB, contains the `.app-footer`/`.sidebar-nav`/`.mobile-bottom-nav` rules that were missing), `tsc`/ESLint clean, App tests 8/8, E2E 6/6.

**Lesson recorded:** when mechanically rewriting import blocks, diff the non-page imports afterwards (`git diff | grep '^-' | grep import | grep -v pages`) — side-effect imports (CSS, polyfills, global registrations) are exactly the ones a lazy-conversion silently destroys.