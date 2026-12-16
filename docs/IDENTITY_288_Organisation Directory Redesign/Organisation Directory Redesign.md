# Organisation Directory Redesign (Issue #288)

**Status:** Implemented (Plan 1 backend + Plan 2 frontend core). This document organised the redesign,
planned the work, and audited the inconsistencies; the **Implementation record** at the bottom states
what shipped, the decisions taken where the issue left choices open, and the known deviations. Line
references below were accurate when written — re-verify before changing code.

**Issue:** https://github.com/romalopes/beachvolleyballhub_api/issues/288
**Target:** the Organisation Directory, spanning backend model/classification/API (`beachvolleyballhub_api`)
and the frontend Tree + List views (`beachvolleyballhub`).

## Source-of-truth references

| Source | What it owns |
| --- | --- |
| Issue #288 body (this doc's origin) | The two-plan spec: Plan 1 backend, Plan 2 frontend |
| IDENTITY_285 — Organisation Explorer UI Redesign | Component responsibilities, states, API principles (frontend detail for Plan 2) |
| IDENTITY_192 — Organisation Plan | Domain model, hierarchy rules, archive-not-delete |
| IDENTITY_231 — Refactor Organisations, Phase 1 | Tree view behaviour, search/expansion specifics |

Where this document and the issue differ, **the issue wins**; this document only reconciles the issue
with the code.

---

## Part 0 — How the issue is organised

Issue #288 is deliberately split into **two plans**:

- **Plan 1 — Organisation Data Model, Classification & API (backend).** Give the directory a reliable
  distinction between **official** organisations (genuine parent-child), **independent** organisations
  (grouped by country), and **other** organisations; add country representation; keep the directory API
  lightweight and compatible; measure performance.
- **Plan 2 — Frontend directory (separate).** A Tree View and a List View that render the Plan 1
  contract: official hierarchy, **virtual** country groups for independent organisations, a separate
  "other" group, search/navigation, keyboard accessibility, responsive, performant at 1,000+ orgs.

A hard constraint threads both plans: **country groups and any grouping are virtual — never
`Organisation` records — and formal affiliation is never inferred from geography or location.**

The current code is a partial Plan 2 (a Tree View exists) built on a Plan 1 that is **not yet done**
(no classification field, no country on organisations). That gap is the substance of Part 3.

---

## Part 1 — Plan 1: Data model, classification & API

### 1. Classification model (official / independent / other)

The directory must distinguish three cases (issue §3):

1. **Official** — genuine organisational structure using real `parent_organisation_id` links.
   Examples: FIVB → Volleyball Australia → {Volleyball NSW, ACT, QLD}. **Do not** infer these links
   from country or location.
2. **Independent** — clubs/communities without a formal parent (e.g. "Beach Volleyball in Bondi").
   They remain independent records; their **geographic grouping is a frontend concern via virtual
   nodes**.
3. **Other** — organisations that cannot be reliably classified. Notably: **do not auto-classify every
   null-parent organisation as independent.**

Assessment to record (issue §3.3): are the existing `organisation_type` values enough to tell
official-with-parent from independent? See Part 3, **I1/I2**. If not, propose a minimal explicit
`classification` attribute with validation + a documented mapping for existing rows — and **never
silently classify ambiguous records**.

### 2. Repository assessment — current data model (grounded)

Before any field is added, this is what exists today.

**`organisations` table** (`db/schema.rb:1032`): `parent_organisation_id`, `name`, `slug`,
`organisation_type` (default `other`), `description`, `status`, `acronym`, `created_by_account_id`,
`requires_approval`, `default_location_id`, `website`, timestamps.
- **No `classification` column.**
- **No represented-country / country column.**
- Indexes already on `parent_organisation_id`, `organisation_type`, `status`, `default_location_id`,
  `acronym`, `slug`, lower(name) unique. Status is check-constrained to `active`/`archived`.

**`organisation_type` values** (`Organisation::ORGANISATION_TYPES`): `international_federation`,
`national_federation`, `state_federation`, `club`, `academy`, `school`, `association`, `other`.

**`locations` table** (`db/schema.rb:888`): includes `locality`, `administrative_area`,
**`country_code` (limit 2)**, and an index `(locality, administrative_area, country_code)`.
`Location` already `normalizes :country_code` to upper-case and validates a length of 2 — so **ISO
3166-1 alpha-2 is already the established country representation at the Location level.**

**Association:** `Organisation belongs_to :default_location` (optional) and
`has_many :organisation_locations`/`:locations`.

Assessment conclusions to write up:
- Country is available **via the default location** (`default_location.country_code`) but **not on the
  organisation itself**. Good for independent clubs; insufficient for national/international bodies
  (see §3).
- `organisation_type` distinguishes federations (official) from clubs/academies/etc., but it **cannot**
  tell "club with a real parent under a federation" from "independent club". A null parent is **not**
  proof of independence (issue §3.3). So `organisation_type` alone is insufficient for the
  official/independent distinction → a minimal `classification` is justified, pending a documented
  mapping.

### 3. Country representation

Rules (issue §4.1):
- **Independent local organisations:** derive country from their primary/default location
  (`default_location.country_code`).
- **National federations:** identify the country they represent.
- **International organisations:** classify as international.
- **Organisations without reliable country information:** allow **unspecified** (must remain valid;
  must not be hidden).

Critical distinction (issue §4.1): an organisation's **headquarters ≠ the country it represents**
(FIVB is not "a Swiss organisation" just because it is headquartered in Switzerland). Therefore the
frontend grouping must use **represented country**, not head-office location.

Identifiers (issue §4.2): **ISO 3166-1 alpha-2** only (AU, BR, US, FR). Do **not** store flag emojis
or translated country names as identifiers. **Reuse** the existing `locations.country_code`
convention; do not duplicate a country table.

Location relationship (issue §4.3):
- Determine whether every independent org has a default location; whether a location always has a
  `country_code`; how orgs without locations are handled; whether country can be reliably derived.
- **Do not** automatically change an organisation's represented country when its default location
  changes.

Recommended minimal shape (to be justified by the assessment, not assumed):
- Add nullable `classification` (`official` / `independent` / `other`) to `organisations`, or an
  equivalent minimal attribute — only if `organisation_type` proves insufficient.
- Add nullable `represented_country_code` (char(2)) for national/international bodies where the
  represented country cannot be derived from the default location. Independent clubs keep deriving
  from `default_location.country_code`.
- Keep both **virtual-grouping friendly**: every org resolves to *a* country bucket, `international`,
  or `unspecified` — none of which is a database record.

### 4. Database changes (minimal, justified)

Introduce only what the assessment justifies (issue §5). Requirements:
- Preserve existing records; safe migrations; no unnecessary duplicate attributes.
- **No virtual country groups as database records.**
- **No artificial parent-child relationships.**
- Existing organisation workflows stay compatible.
- A new classification field needs a **documented mapping strategy**; ambiguous rows are **not**
  silently classified.

Candidate changes (pending assessment):
- `classification` (enum/check-constrained) with mapping of existing rows by `organisation_type` +
  parent presence, leaving genuinely ambiguous rows as `other`.
- `represented_country_code` char(2), nullable, ISO alpha-2, for national/international bodies.
- Indexes to support directory grouping/filtering (e.g. on `classification`,
  `represented_country_code`). Only add indexes the query plan shows are needed.

### 5. Lightweight directory API

The existing `GET /api/v1/organisations?tree=1` already returns the whole hierarchy in one unpaginated
response, organised already excludes nested members/groups, and returns counts via grouped queries
(`OrganisationsController#index`, `tree_metadata`). The issue's job is to **optimise/extend** this, not
replace it.

Suggested directory fields (issue §6):
`id`, `name`, `acronym`, `parent_id`, `organisation_type`, **`classification`**, `logo` URL if shown,
`status`, `members_count`, `groups_count`, `children_count`, `default_location.locality`,
**country code + display information**.

Exclude: `description`, `website`, `created_by_account`, timestamps, full associated records.

Reconcile with the current `tree_metadata` names (see Part 3, **I5**): the code uses
`parent_organisation_id`, `member_count`, `group_count`, `child_count`, `default_location: { locality }`.
The plan must pick **one** naming and add the missing `classification` + country fields. Both Tree View
and List View (Plan 2) must consume the **same** dataset.

Compatibility (issue §6): preserve existing endpoint behaviour where possible; do not break the current
SPA or the organisation detail page; document any response changes.

### 6. Query performance (issue §7)

Review for N+1s, inefficient counts, unnecessary associations/columns, duplicate queries, excessive
serialization. Counts must come from aggregate/grouped queries, not by loading records. The current
`index` already hoists `child_counts`, `membership_counts` (active only) and `group_counts` (active only)
into grouped queries — keep that pattern. Test with representative datasets.

### 7. Backend tests (issue §8)

- **Classification:** official, independent, other, no-parent, international.
- **Country:** derived from default location; national represented country; missing country;
  international; location change must **not** change represented country.
- **API:** required fields present; unnecessary fields excluded; correct parent ids; correct counts;
  correct country info; existing-endpoint compatibility.
- **Performance:** query count; N+1 detection; efficient counts; response size.

### 8. Plan 1 phases & acceptance (issue §9–§11)

Phases: (1) repository assessment → data contract; (2) classification + country design → approved model;
(3) minimal DB changes → tested; (4) lightweight serializer/endpoint → stable API; (5) backend tests.

Acceptance: official hierarchy preserved; independents stay independent; country available where
appropriate; international handled; missing country valid; **no artificial country/parent records**;
API supplies every Plan 2 field; counts efficient; no unnecessary records loaded; existing workflows
functional; performance measured; backend tests pass.

---

## Part 2 — Plan 2: Frontend directory (Tree View + List View)

Plan 2 consumes the Plan 1 contract. It must **not** re-derive classification or country logic, must
**not** create fake `Organisation` records, and must **not** infer affiliation from geography.

### Target structure

1. **Official hierarchy** — render genuine parent-child relationships from `parent_organisation_id`.
2. **Independent organisations** — grouped under **virtual country nodes** (derived from represented
   country), which are UI-only and never persisted.
3. **Other organisations** — a separate section for records that cannot be classified.
4. **Missing country** — must **not** hide an organisation; bucket it visibly (e.g. "Unspecified") so
   it is still reachable.

### Current frontend snapshot (what exists)

- `src/pages/Organisations.tsx` — page orchestrator; loads `?tree=1`, flattens rows, search, type/status
  filters, expand/collapse, persisted collapsed state (`localStorage['organisations-collapsed']`).
- `src/components/OrganisationTreeRow.tsx` — the row actually rendered.
- `src/components/OrganisationIdentity.tsx` — logo → acronym → generic icon.
- `src/components/OrganisationTreeNode.tsx` — a recursive variant that is **orphaned** (nothing imports
  it) and duplicates the actions menu.
- `src/App.css` — six-column grid at wide widths (`App.css:9047`), stacked column at `≤640px`
  (`App.css:9560`).

**Gap vs Plan 2:** there is no country grouping, no virtual country nodes, no "other" section, no List
View, and no `classification`/country data to group by. The Tree View is flat-list-drawn from a single
hierarchy; it cannot yet show independents-by-country.

### UX and behaviour requirements (issue Plan 2, phases 2–7 & §14)

- **Tree engine (Phase 2):** official hierarchy + country grouping + other grouping + flattened visible
  rows + expansion state.
- **Tree View (Phase 3):** replace nested cards with compact continuous rows; country groups; clearer
  hierarchy indicators; contextual actions; responsive layout.
- **Search & navigation (Phase 4):** search fields; result counter; next/previous with **wrap-around**;
  automatic expansion to reveal matches; focus + scroll; **clearing search restores expansion
  preferences**; keyboard accessibility.
- **List View (Phase 5):** flat list; sorting; filters; reuse search; **switching Tree/List must not
  trigger API calls** (same dataset).
- **Performance & cleanup (Phase 6):** profile renders and API calls; test large datasets; evaluate
  virtualization; **remove the obsolete duplicate component**; update docs.
- **Final validation (Phase 7):** existing workflows, permissions, responsive, light/dark themes,
  frontend tests, API compatibility.

Visual/interaction rules carried from IDENTITY_285: logo/acronym immediately beside every name; accurate
**Members** and **Groups** counts (direct, active, never faked as zero); compact rows; consistent
type/status; existing theme tokens only.

### Plan 2 acceptance (issue §14)

Official hierarchy shown; independents grouped by country; **country nodes virtual, not records**;
"other" handled separately; **missing country does not hide orgs**; compact continuous rows; search
auto-expands and focuses; wrap-around navigation; clearing search restores expansion; Tree and List use
the **same dataset**; search/sort/filter/expand generate **no API requests**; responsive; keyboard
navigation works; performance validated with **≥1,000 synthetic organisations**; existing workflows
remain functional.

---

## Part 3 — Inconsistency register (issue vs code) — the deliverable

Each item: what the **issue requires**, what the **code does**, evidence, severity, resolution.
Severity: **High** = blocks Plan 1/2 or is a broken contract; **Medium** = will drift or mislead;
**Low** = cosmetic/naming.

### I1 — No `classification` attribute — **High**
- **Issue:** distinguish official / independent / other; do not treat null parent as independent
  (§3.1–§3.3).
- **Code:** `organisations` has only `organisation_type` (`db/schema.rb:1036`); values are
  federation/club/academy/etc. There is no way to mark an organisation as official-with-parent vs
  independent. `organisation_type` cannot separate "club under a federation" from "independent club".
- **Resolution:** Plan 1 assessment decides whether `organisation_type` suffices (it likely does not);
  if not, add a minimal `classification` with check constraint + documented mapping, leaving ambiguous
  rows `other` (never silently classified).

### I2 — No country / represented-country on organisations — **High**
- **Issue:** country is central; national bodies identify the country they represent; HQ ≠ represented
  country; ISO alpha-2; reuse existing representation (§4).
- **Code:** `organisations` has **no** country column. Country exists only on `locations.country_code`
  (already ISO alpha-2, `db/schema.rb:895`), reachable via `default_location`.
- **Resolution:** derive country for independent orgs from `default_location.country_code`; add a
  nullable `represented_country_code` (char(2)) for national/international bodies. Reuse ISO alpha-2;
  add no country lookup table.

### I3 — Directory API returns no country → country grouping is impossible — **High**
- **Issue:** directory serializer must include country code + display info (§6); Plan 2 groups
  independents by country.
- **Code:** `tree_metadata` returns `default_location: { locality }` only
  (`organisations_controller.rb:961`). No `country_code`, no `classification`. The SPA therefore cannot
  build virtual country groups, an "other" section, or a List View grouped by country.
- **Resolution:** extend `tree_metadata` with `classification`, `represented_country_code` (or resolved
  `country_code`) and a display name; keep `default_location.locality`.

### I4 — `locality` search is dead — **Medium**
- **Issue:** search must work across the directory dataset (Plan 2 Phase 4).
- **Code:** `api.ts` declares `locality: string | null` and `Organisations.tsx` searches
  `org.locality?.toLowerCase()`, but `tree_metadata` returns `default_location: { locality }`, not a
  top-level `locality` — so `org.locality` is always `undefined` and the locality branch never matches
  (guarded by `?.`, so no crash).
- **Resolution:** either expose top-level `locality` in `tree_metadata`, or read
  `org.default_location?.locality` in the page and fix the type. One contract, not two.

### I5 — Field-name drift between issue's suggested contract and `tree_metadata` — **Medium**
- **Issue (suggested):** `parent_id`, `members_count`, `groups_count`, `children_count`,
  `classification`, country code + display.
- **Code:** `parent_organisation_id`, `member_count`, `group_count`, `child_count`; no
  `classification`/country.
- **Resolution:** the issue calls these "suggested fields" and to preserve compatibility; keep the
  existing names (least churn for the SPA) and **add** classification + country. Document the final
  contract in the handover (§12) so Plan 2 does not re-invent names.

### I6 — No List View; "same dataset for Tree + List" not achievable yet — **High**
- **Issue:** Plan 2 Phase 5 requires a List View (sort/filter/reuse search) that shares the exact same
  dataset as the Tree View, with **no API calls on view switch** (§14).
- **Code:** only a Tree View exists; there is no List View and no shared dataset layer for two views.
- **Resolution:** build both views over one in-memory dataset loaded once from the directory endpoint;
  switching views must not refetch.

### I7 — Orphaned duplicate tree component — **Medium**
- **Code:** `OrganisationTreeNode.tsx` duplicates the row/actions but **nothing imports it**;
  `Organisations.tsx` renders `OrganisationTreeRow.tsx` only. Two divergent implementations.
- **Resolution:** delete `OrganisationTreeNode.tsx` or consolidate into one shared row +
  `OrganisationActionsMenu`. Plan 2 Phase 6 explicitly requires removing obsolete implementations.

### I8 — Row actions are non-functional placeholders — **Medium**
- **Code:** in `OrganisationTreeRow.tsx`/`OrganisationTreeNode.tsx` the Archive/Restore/Delete handlers
  are `/* … action */` no-ops; View/Edit navigate via `window.location.href` (full reload).
- **Issue:** Plan 2 Phase 3 requires contextual actions; existing workflows must remain functional.
- **Resolution:** wire actions to the existing API (`archiveOrganisation`, `restoreOrganisation`,
  `deleteOrganisation`) and the router, gated by `can_edit`/`can_delete`; render only supported actions.

### I9 — `role="tree"` without `treeitem` semantics or keyboard nav — **Medium**
- **Issue:** Plan 2 Phase 4 requires keyboard accessibility.
- **Code:** `Organisations.tsx` sets `role="tree"` (~527) but rows are plain `<li>` with no
  `treeitem` role, roving tabindex, or arrow-key navigation.
- **Resolution:** implement full `tree`/`treeitem`/`group` keyboard semantics, or drop `role="tree"`
  and use accessible buttons until it is built.

### I10 — Tree payload typed as full `Organisation` but missing fields — **Low/Medium**
- **Code:** `Organisation` in `api.ts` marks `can_manage_members`, `can_approve_members`,
  `requires_approval`, `approval_required`, `website`, `description`, timestamps as non-optional, but
  `tree_metadata` returns none of these. The tree rows are not type-complete (no live crash today
  because the page does not read them).
- **Resolution:** add a dedicated `OrganisationDirectoryRow`/`Summary` type matching the directory
  serializer; keep full `Organisation` for `show`.

### Consistency confirmed (no action needed)
- **Trailing memberships/groups excluded:** `tree=1` already returns counts only, not nested
  member/group records — matches issue §6's note that the current endpoint is already lean. ✅
- **Efficient counts:** `index` hoists `child_counts`, `membership_counts` (active), `group_counts`
  (active) into grouped queries — matches issue §7. ✅
- **Counts direct & active-only:** `member_count`/`group_count` are direct and active-only. ✅
- **Archive-not-delete:** `status` is check-constrained `active`/`archived`; archive keeps the node. ✅
- **`?tree=1` unpaginated:** intentional so the whole hierarchy renders; other callers stay paginated. ✅
- **Location country is ISO alpha-2:** `locations.country_code` is limit-2 and normalised upper-case —
  directly reusable by Plan 1. ✅

---

## Part 4 — Consolidated execution plan

Sequenced so Plan 1 lands its contract before Plan 2 consumes it. Checkboxes record what has shipped.

### Plan 1 — Backend (issue §9)
- [x] **P1.1 Assessment:** documented in §2–§3 (model, classification possibilities, country/location
      relationships, required API changes, data inconsistencies).
- [x] **P1.2 Classification + country design:** `organisation_type` was judged insufficient (I1);
      `classification` (`official`/`independent`/`other`, nil = unclassified) and
      `represented_country_code` (ISO alpha-2) defined; mapping strategy in the migration.
- [x] **P1.3 DB implementation:** migration `20261216090000_add_classification_and_represented_country_to_organisations`
      — two nullable columns, check constraints, two indexes, and the documented backfill (children and
      federation roots → `official`; national/state federation roots get a represented country from
      their default location; everything else stays nil).
- [x] **P1.4 API:** `tree_metadata` returns `classification` (resolved), `country_code` (resolved) and
      top-level `locality`; the per-row depth CTE was replaced by one in-memory pass
      (`directory_depths`); existing field names kept (I5).
- [x] **P1.5 Backend tests:** 5 model tests + 2 controller tests (classification buckets, ISO
      normalisation/rejection, country resolution, admin-only update gating, payload shape/leanness).

### Plan 2 — Frontend (issue §10 phases 1–7)
- [x] **P2.1 Assessment:** the shipped Tree View reconciled with the Plan 1 contract; reusable
      components (`OrganisationIdentity`, `OrganisationTreeRow`) kept and extended.
- [x] **P2.2 Tree engine:** `buildSections` splits one dataset into the official hierarchy, virtual
      country groups and the Other section; children follow their parent; an archived-parent orphan
      becomes a root instead of disappearing.
- [x] **P2.3 Tree View:** country-group and Other headers (collapsible, persisted), compact rows,
      contextual actions wired to the API (I8), responsive rules unchanged.
- [x] **P2.4 Search & navigation:** counter, wrap-around prev/next, auto-expand of ancestors *and* the
      containing group, focus + scroll, expansion restored on clear, `aria-activedescendant` +
      Arrow/Enter/Space/Home/End keyboard navigation (I9).
- [x] **P2.5 List View:** flat sortable table over the same dataset; switching views and sorting
      generate no API requests (I6).
- [x] **P2.6 Performance & cleanup:** orphaned `OrganisationTreeNode.tsx` deleted (I7); backend depth
      N+1 removed; large-dataset/virtualization profiling still open.
- [ ] **P2.7 Final validation:** automated suites pass (36/36 frontend page tests; backend org tests
      green apart from one pre-existing failure); manual responsive/theme walkthrough and the
      ≥1,000-organisation load check remain to be done.

---

## Part 5 — Open decisions / ambiguities to resolve (do not guess)

1. **Is `organisation_type` enough?** If yes, derive classification from type + parent; if no, add the
   minimal `classification` field and a mapping. **Do not** auto-classify ambiguous rows (I1).
2. **Represented country source:** for national/international bodies, is it an explicit
   `represented_country_code`, or derivable (and if so how, without using HQ)? HQ ≠ represented (§3).
3. **Null-parent handling:** confirm null parent ≠ independent; how to bucket unknown records without
   hiding them.
4. **Contract naming:** keep current `member_count`/`parent_organisation_id`/... or adopt the issue's
   suggested names? (Recommend keep + extend, per §6 "preserve behaviour".)
5. **Country display name:** derive client-side (`Intl.DisplayNames` from the ISO code) vs. server
   field — but **never** store translated names as identifiers.

---

## Part 6 — Handover from Plan 1 to Plan 2 (issue §12)

Before Plan 2 starts, publish:
- Final classification rules.
- Final country representation rules.
- The lightweight API response **example**.
- Field definitions and types.
- Endpoint documentation.
- Backend test results.
- Known limitations / ambiguous existing records.

Plan 2 must consume this contract, not redefine the data model.

---

## Final guidance

This is an organising/planning artifact derived from the real issue text; confirm each inconsistency
still exists at the cited locations before coding. Prefer extending existing models, serializers and
components over parallel implementations. Preserve existing workflows and permissions. **Above all:**
keep country/grouping **virtual**, never invent `Organisation` records, and never infer formal
affiliation from geography or the head-office location.


---

## Implementation record (December 2026)

What shipped, in the order it was built. Nothing has been committed; the work sits in the working trees
of both repositories.

### Backend (`beachvolleyballhub_api`)

| File | Change |
| --- | --- |
| `db/migrate/20261216090000_add_classification_and_represented_country_to_organisations.rb` | New. Adds nullable `classification` and `represented_country_code` (char 2) with check constraints (`organisations_classification`, `organisations_represented_country_code_iso_alpha_2`), indexes on both, and the documented backfill. Reversible via `down`. |
| `app/models/organisation.rb` | `CLASSIFICATIONS` constant with the classification rules as comments; `normalizes :represented_country_code` (upcase-or-nil, same discipline as `Location`); inclusion + ISO-alpha-2 format validations (both allow nil); `resolved_classification` (nil → `other`, presentation only); `directory_country_code` (represented country wins; independents derive from `default_location.country_code`; nobody else inherits a headquarters country). |
| `app/controllers/api/v1/organisations_controller.rb` | `tree_metadata` now returns `classification` (resolved), `country_code` (resolved) and top-level `locality`; the nested `default_location` object was dropped from the tree payload (I3/I4 — see deviations); new `directory_depths` replaces one recursive-CTE-per-row with a single in-memory walk (issue §7); `organisation_params` accepts the two new fields; `updatable_organisation_params` strips both for non-admins, exactly like re-parenting. |
| `test/fixtures/organisations.yml` | Explicit `classification` on every fixture: the federation tree is `official`, `maroubra_club` is `independent` (a human decision the backfill deliberately does not make), `retired_association` stays nil to pin the unclassified state. |
| `test/models/organisation_test.rb` | 5 new tests: bucket acceptance + nil, ISO normalisation and rejection ("AUS", "1Z"), represented country beating the location, independent-only derivation (the FIVB-not-Swiss rule), and a country-less organisation staying valid. |
| `test/controllers/api/v1/organisations_controller_test.rb` | 2 new tests: the tree payload carries classification/country/locality and stays lean (no description/website/timestamps/nested location); classification + represented country are dropped for a curator and applied for an admin. |

**Verification:** 51/51 model tests and 129 controller tests green, except
`test_the_coach_list_returns_the_organisation_s_active_coach_members`, which fails identically at
`HEAD` (verified by stashing this work) and is out of scope here. `rubocop` clean on all touched files.
The migration ran against the development database; the backfill left the independent clubs (Bondi,
Clovelly, Tamarama, BeachVolleyball.com) unclassified rather than guessing.


### Frontend (`beachvolleyballhub`)

| File | Change |
| --- | --- |
| `src/api.ts` | `OrganisationClassification` type; optional `classification` and `country_code` on `Organisation`; `locality` doc updated (now genuinely top-level from the tree endpoint). |
| `src/components/OrganisationActionsMenu.tsx` | New. The single actions menu (was duplicated in two row components): permission-gated items — Edit/Archive/Restore under `can_edit` (Archive only for active, Restore only for archived), Delete under `can_delete` — closes on outside click and Escape, stops propagation so a menu click never navigates the row. |
| `src/components/OrganisationTreeRow.tsx` | Uses the shared menu via an `onAction` callback; render `depth` override (country-grouped rows shift one level); `role="treeitem"`, `aria-level`, `aria-expanded`, `data-slug`/`data-depth`/`data-org-id` for the keyboard layer. |
| `src/components/OrganisationTreeNode.tsx` | **Deleted** (I7) — an orphaned duplicate whose private actions menu had drifted from the real row. |
| `src/pages/Organisations.tsx` | `buildSections` tree engine: official hierarchy first, then independent organisations under **virtual** country groups (labelled via `Intl.DisplayNames` from the ISO code, "Unspecified country" for nil), then an "Other organisations" section for unclassified records; children follow their parent; a child whose parent is absent from the filtered dataset becomes a root instead of vanishing. Country groups and Other are collapsible, persisted under `organisations-group-collapsed`. List View: a sortable table over the same dataset — switching views, sorting and filtering never refetch. Search now matches in display order, expands the containing group, and shows "No organisations match your search." when nothing hits. Keyboard: the tree container takes focus and exposes Arrow/Enter/Space/Home/End via `aria-activedescendant`. Row actions wired: view/edit navigate, archive/restore call the API and reload, delete confirms first (the server refuses anything with members or children). |
| `src/App.css` | View toggle, virtual group headers, no-results strip, and the list table — all on existing theme tokens. |
| `src/pages/Organisations.test.tsx` | 10 new tests in two blocks: country grouping, unspecified country, Other section, group collapse/reopen, list view without refetch + sorting, archive via menu, permission-gated menu, delete confirmation, no-results message, arrow-key cursor movement. |
| `src/pages/Identity.test.tsx` | One-line fix: the fixture was missing `locality`, which had broken `tsc -b` at `HEAD`. |

**Verification:** `tsc -b` fully green (it was failing at `HEAD`); Organisations suite 36/36. The full
vitest suite reports failures in unrelated files (`Sidebar`, `Training`, `Tournaments`, `Schedule`,
`PlayerDetail`, `CoachDetail`, `Identity`, `ClaimInvitationPanel`, `ProfileManagementDashboard`, …)
that reproduce identically with this work stashed — pre-existing environmental issues, not touched
here.

### Decisions taken where the issue left choices open (§14 questions)

1. **`organisation_type` is not sufficient** (I1): a club under a federation and an independent club
   are both `club`, and a nil parent proves nothing — so a minimal `classification` column was added,
   nilable, with the mapping documented in the migration. Ambiguous rows stay nil and present as
   "Other"; nothing is silently classified.
2. **Represented country** is an explicit `represented_country_code` on the organisation. The one-time
   backfill seeds it from the default location for national/state federation roots only — the types
   whose name binds them to a country — and never for international bodies, so FIVB is not Swiss.
   Later location changes cannot move it (issue §4.3).
3. **Country for the directory** is resolved server-side into a single `country_code`
   (represented country, else the location country for independents), so the frontend never
   re-derives classification logic (Plan 2 constraint).
4. **Contract naming** kept as shipped (`member_count`, `parent_organisation_id`, …) — the issue's
   field list was "suggested" and compatibility was preferred (I5). The additions are additive.
5. **Country display names** are derived in the browser (`Intl.DisplayNames`) from the ISO code —
   no translated names stored anywhere.

### Known deviations from the previous API response

- The tree payload no longer nests `default_location: { locality }`; it returns top-level `locality`
  plus `country_code` and `classification`. Nothing outside the directory consumed the nested object,
  and the change is recorded here per the issue's "document any changes to the API response".

### Still open

- The ≥1,000-organisation performance check and any virtualization decision (P2.7).
- An admin surface for setting `classification` / `represented_country_code` (the API accepts them
  from admins; no form yet).
- The pre-existing coach-list test failure and the unrelated failing frontend files.

