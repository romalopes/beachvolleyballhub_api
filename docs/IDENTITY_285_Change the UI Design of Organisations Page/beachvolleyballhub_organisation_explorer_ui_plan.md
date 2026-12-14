# BeachVolleyballHub — Organisation Explorer UI Redesign

## Detailed design and implementation plan

**Target area:** `organisations.tsx` and its supporting components  
**Product:** BeachVolleyballHub (BVBH)  
**Design direction:** A modern organisation directory combined with a compact, expandable file-explorer tree  
**Status:** Proposed implementation plan. The coding agent must inspect the repositories and existing implementation before changing code.

---

## 1. Purpose

Redesign the organisation list so users can understand and navigate the organisation hierarchy quickly, even as the number of organisations grows.

The current interface presents organisations as separate bordered cards. Although indentation and expansion communicate some hierarchy, repeated cards, generous vertical spacing, inconsistent image fallbacks and competing metadata make the tree harder to scan.

The proposed interface combines:

- The hierarchy and expand/collapse behaviour of a file explorer.
- The scanability of a directory-style list with aligned information columns.
- A clear organisation identity mark **immediately beside every organisation name**.
- Organisation type and status.
- Both **Members** and **Groups** counts.
- Search and filtering controls.
- Contextual actions that do not permanently occupy attention in every row.

**Do not replace the hierarchy with a flat table.** Parent-child relationships are important and must remain visible and understandable.

## 2. Design reference and key requirements

Use the Organisation Explorer mockup generated in the conversation as the visual reference, with the following explicit requirements:

1. Page heading: organisation icon, “Organisations” title and short description.
2. Toolbar: search, organisation-type filters, status filter and Expand all / Collapse all control.
3. Compact directory header and rows.
4. Organisation identity placed directly beside the organisation name:
   - Display the organisation's logo when available.
   - Otherwise display its acronym/initials.
   - If neither can be generated, display a generic organisation icon.
5. Visible hierarchy through indentation, expand/collapse chevrons and subtle connector lines.
6. Information columns:
   - Organisation
   - Type
   - Status
   - Members
   - Groups
   - Actions
7. A contextual three-dot menu at the end of each row.
8. Restrained teal accent, neutral surfaces, subtle separators and consistent spacing.

The mockup is a design illustration, not a source of application data. Names, counts, statuses, hierarchy, logos and acronyms must come from the real application data. Do not copy illustrative values from the mockup.

### Important identity placement

The logo/acronym must be part of the Organisation cell, visually adjacent to the organisation name. It must not be placed in a distant column or omitted for child organisations.

Example structure:

`[expand] [logo/acronym] Organisation name`

Every organisation row, at every hierarchy depth, follows the same identity rule.

### Important count requirement

Show **both Members and Groups counts** as separate columns on desktop, provided the existing application can supply accurate and appropriately authorised counts.

Do not infer group counts from member counts, and do not invent either count. Inspect the existing API and data model before deciding how the values are obtained.

---

## 3. Goals

### 3.1 User experience goals

- Make parent-child relationships immediately understandable.
- Display more organisations in less vertical space.
- Make long organisation names and deep hierarchies manageable.
- Make organisation identity, type and status easy to scan.
- Show the number of members and groups for each organisation.
- Provide consistent logo and acronym fallback behaviour.
- Preserve existing access rules and organisation-management workflows.
- Work well on desktop, tablet and mobile.
- Remain consistent with BVBH's existing visual system and light/dark themes.

### 3.2 Engineering goals

- Reuse existing API data, types, hooks, utilities and permission checks.
- Avoid duplicating hierarchy-building, filtering, count or authorisation logic.
- Keep the page component focused on orchestration.
- Extract reusable UI pieces only where they provide a clear separation of responsibility.
- Preserve existing routes, actions, analytics and loading/error behaviour.
- Add or update tests based on the actual test infrastructure.

## 4. Non-goals

Unless repository inspection demonstrates that they are already part of the requirements, this redesign must not:

- Change the organisation domain model or hierarchy rules.
- Change which organisation types can be parents or children.
- Introduce new membership or group-management workflows.
- Change organisation membership, group membership or invitation semantics.
- Change role permissions or access-control rules.
- Add bulk-management operations.
- Introduce drag-and-drop hierarchy editing.
- Change organisation creation, editing or deactivation semantics.
- Introduce a new UI library or design system without a demonstrated need.

This is primarily a presentation and interaction redesign. Any required API or domain changes must be separately justified.

---

# 5. Repository-first investigation

Before writing code, inspect the complete relevant frontend and API implementation. The agent must not assume the screenshot reflects the current data model.

## 5.1 Frontend inspection

Inspect:

- `organisations.tsx` (confirm the exact path and casing).
- Components imported by the page.
- Organisation hooks, queries, API clients and TypeScript types.
- Existing tree, table, list, avatar, badge, dropdown and tooltip components.
- Existing search and filter patterns.
- Existing responsive breakpoints.
- Existing light/dark theme tokens.
- Routing and organisation detail navigation.
- Loading, empty, error and permission-denied states.
- Existing tests and test utilities.

Search for other screens that display organisations, members, groups or nested records. Reuse established patterns rather than creating parallel implementations.

## 5.2 API and data-model inspection

Inspect the API repository and identify:

- Organisation model and parent-child association.
- How the hierarchy is fetched and represented.
- Whether the frontend receives nested organisations or a flat collection with parent IDs.
- Organisation logo/image fields and asset delivery.
- Acronym, short name or code fields, if any.
- Organisation status and type fields.
- Membership associations and existing member-count methods/scopes.
- Group model and organisation association.
- Whether groups belong directly to an organisation, and whether child organisations' groups are included in any existing count.
- Existing serializers, presenters, endpoints and policies.
- Existing pagination, eager loading and query performance.
- Relevant request/model/query tests.

Do not add a new endpoint or database field until confirming that existing responses and associations cannot provide the required information efficiently and securely.

## 5.3 Deliver an investigation summary first

Before implementation, report:

1. Existing page/component structure.
2. Existing hierarchy data shape and expansion behaviour.
3. Existing logo/acronym fields and fallback options.
4. How member counts can be obtained.
5. How group counts can be obtained.
6. Whether counts are direct or include descendants.
7. Existing permissions governing visibility.
8. Existing reusable components and design tokens.
9. Identified duplication, performance risks and test coverage.
10. Any proposed API change, with justification.

Then proceed with the implementation plan, adjusting it where the repository reveals a better or necessary approach.

---

# 6. Proposed page structure

## 6.1 Page heading

At the top of the page:

- Organisation icon.
- Heading: **Organisations**.
- Short explanatory text, for example: “Browse and manage your organisation network.”

Requirements:

- Reuse existing page-heading patterns and typography.
- Use existing BVBH iconography where possible.
- Keep the heading responsive.
- Do not introduce a large decorative illustration.

## 6.2 Toolbar

Place the toolbar directly above the directory.

### Search

Placeholder: `Search organisations...`

Expected behaviour:

- Search by organisation name.
- If an acronym or short code exists, consider searching it too.
- Use the existing search implementation if one exists.
- Avoid a new API request for every keystroke unless that is already the established pattern.
- If search is client-side, keep it efficient for the expected data volume.
- When a child matches, show the ancestor path needed to understand where it belongs.
- Expand the relevant ancestors automatically while search is active, if consistent with existing interaction patterns.
- Clearing the search should restore the user's previous expansion state where practical.

The coding agent must inspect whether the current page uses server-side or client-side filtering and preserve the established approach unless there is a clear reason to change it.

### Organisation-type filters

The mockup illustrates:

- All
- Federations
- Clubs
- Other

These are examples, not permission to hard-code a new taxonomy.

Requirements:

- Inspect the actual organisation type enum, constants and API values.
- Use canonical values and labels.
- Include only useful filters supported by the current data model.
- Keep the active filter visually distinct.
- Ensure filters work together with search and status filters.
- Do not silently omit organisation types that do not fit the mockup's labels.

If there are many organisation types, consider a compact select control rather than a long row of chips.

### Status filter

The mockup shows an Active filter.

Requirements:

- Inspect actual status values and existing filtering behaviour.
- Support only statuses that genuinely exist.
- Do not assume every organisation has only Active/Inactive states.
- Keep the default consistent with the current page's behaviour.
- Use subtle status indicators rather than large, attention-grabbing badges.

### Expand/collapse controls

Provide an **Expand all** / **Collapse all** control when useful.

Requirements:

- Expand only nodes that actually have children.
- Avoid rendering expand controls on leaf nodes.
- Consider a maximum expansion depth or performance safeguard if the hierarchy can be large.
- Keep the control accessible and clearly labelled.
- Do not allow expansion state to become inconsistent with filtered results.

---

# 7. Directory and tree layout

## 7.1 Desktop layout

Use a directory-style layout with a stable header and compact rows.

Recommended columns:

| Column | Content |
|---|---|
| Organisation | Expand/collapse control, logo/acronym and organisation name |
| Type | Organisation category |
| Status | Current status |
| Members | Number of members belonging to the organisation, according to the agreed counting rule |
| Groups | Number of groups belonging to the organisation, according to the agreed counting rule |
| Actions | Contextual menu |

The Organisation column should receive most of the available width. Members and Groups should be compact, consistently aligned numeric columns.

The directory should align column headings and row values consistently. Avoid a separate card border around every organisation.

### Column presentation

- **Organisation:** identity mark immediately beside the name; hierarchy indentation is within this cell.
- **Type:** quiet neutral pill or secondary text.
- **Status:** small dot and readable status label.
- **Members:** people icon may be used alongside the number, provided it does not clutter the row.
- **Groups:** group/users icon may be used alongside the number.
- **Actions:** compact overflow menu.

Use tabular numerals where supported so count values align visually.

## 7.2 Member count semantics

The Members column must show a count that has a clear, documented meaning.

The agent must establish:

- Whether the count means current members only or all membership records.
- Whether inactive, suspended, pending or invited memberships are included.
- Whether duplicate people or multiple profiles can affect the count.
- Whether the count is limited to direct organisation membership.
- Whether a user can see the count under current permissions.

**Recommended default:** count active/current members directly associated with that organisation, if that is consistent with the existing domain and product behaviour.

Do not include members of child organisations unless the product already defines the count as a descendant-inclusive total. If the existing behaviour differs, preserve it or raise the discrepancy for a decision.

## 7.3 Group count semantics

The Groups column must show the number of groups associated with each organisation.

The agent must establish:

- Which group model/association represents an organisation's groups.
- Whether a group can exist without an organisation.
- Whether groups belong to exactly one organisation or can be associated with more than one.
- Whether inactive, archived or deleted groups are counted.
- Whether groups created by users who are members of an organisation are necessarily linked to that organisation.
- Whether the current product rules require organisation membership before joining an organisation-linked group.

**Recommended default:** count active, non-deleted groups directly linked to that organisation, if those concepts exist in the current model.

Do not count all groups whose members happen to belong to the organisation. Do not count groups belonging to child organisations in the parent row unless the product already defines a recursive total.

The number displayed must represent the organisation's groups, not a guessed or inferred number.

## 7.4 Count loading and unavailable states

- Prefer counts included in the existing organisation response or efficiently aggregated by the API.
- Avoid one request per row.
- Avoid N+1 database queries.
- Do not fetch all memberships or groups into the browser solely to calculate totals.
- If counts are loaded separately, use a batched endpoint or another established efficient pattern.
- Show a subtle loading placeholder while counts load.
- If a count is genuinely unavailable or the user is not authorised to see it, use a consistent neutral placeholder or omit the value according to product conventions.
- Do not show `0` when the value is unknown or failed to load.
- Distinguish a real zero from an unavailable count.

## 7.5 Compact row anatomy

Each organisation row should contain:

1. Expand/collapse control, only when children exist.
2. Organisation logo or acronym/initials.
3. Organisation name.
4. Organisation type.
5. Status indicator.
6. Members count.
7. Groups count.
8. Contextual actions, subject to permissions.

The logo/acronym must be immediately adjacent to the name and appear for every row, including nested child organisations.

The organisation name is the primary content.

The row should be compact but comfortably clickable and readable.

### Row interaction

Inspect current behaviour before implementation.

Recommended interaction model:

- Clicking the organisation name or main row area opens the existing organisation detail/view destination.
- Clicking the chevron expands or collapses the branch without navigating.
- Clicking the action menu opens available actions without triggering row navigation.
- Keyboard users can focus and activate the same controls.
- Selected/current organisation state is visually clear if the existing page supports selection.

Avoid nested buttons or interactive controls inside another button. Use valid, accessible interaction structures.

## 7.6 Hierarchy indentation and connector lines

Use indentation to communicate depth, supported by subtle connector lines.

Requirements:

- Each depth level has a consistent indentation increment.
- Connector lines visually connect children to their parent branch.
- Lines are low contrast and do not compete with organisation names.
- Expand/collapse controls align consistently across levels.
- Deep hierarchies must not push the organisation name off-screen.
- On narrow screens, reduce indentation or use another responsive treatment.
- Avoid horizontal scrolling as the default mobile experience.

The tree must be rendered from actual parent-child relationships, not inferred from organisation names or organisation types.

## 7.7 Expanded and collapsed states

Define and test:

- A node with no children.
- A collapsed node with children.
- An expanded node with children.
- A node with multiple levels of descendants.
- An empty child list.
- A filtered result whose matching node is several levels deep.
- A hierarchy containing inactive or otherwise filtered nodes.

The initial expansion state should be based on existing page behaviour and usability findings. A reasonable starting proposal is to show the top level and one additional level, but validate this against actual hierarchy depth and user expectations.

Do not automatically expand a very large hierarchy if it would make the page slow or overwhelming.

---

# 8. Organisation identity: logo or acronym

Create or reuse one consistent organisation identity component.

### Display priority

1. Valid organisation logo, when available.
2. Existing organisation acronym or short code, when available.
3. Initials derived from the organisation name.
4. Generic organisation icon if a meaningful acronym/initials cannot be generated.

### Placement

The identity mark must be directly beside the organisation name in the Organisation column:

`[expand/collapse] [logo or acronym] [organisation name]`

This applies to every organisation row at every depth. Do not place the logo in a separate distant column.

### Requirements

- All identity marks use consistent dimensions.
- Use consistent border radius and alignment.
- Broken or unavailable images fall back gracefully.
- Handle image loading errors.
- Provide meaningful alternative text where appropriate.
- Do not assume every organisation has a short code.
- Avoid generating confusing initials for long or multilingual names.
- Reuse existing image transformation or asset helpers.
- The identity component must not independently fetch data already loaded by the page.

### Acronym generation

Prefer a canonical acronym/short-code field already in the data model. Only derive initials when no canonical value exists.

If initials are derived:

- Use a predictable rule.
- Avoid including common connector words where appropriate.
- Keep the displayed acronym short enough for the identity container.
- Do not persist a derived value back to the database unless separately required.

---

# 9. Status and organisation type presentation

## 9.1 Organisation type

Display the type as secondary information.

Examples in the reference include:

- International Federation
- National Federation
- State Federation
- Club
- Other

Use actual values and labels from the application.

Prefer a quiet neutral pill or secondary text. Avoid strong colours for every type.

## 9.2 Status

Use a small status indicator with a readable text label.

Possible treatment:

- Small dot.
- Status text.
- Subtle background when appropriate.

Requirements:

- Colour must not be the only way to communicate status.
- Use the application's real status values.
- Maintain sufficient contrast in light and dark themes.
- Avoid displaying Active on every row if the interface can communicate the default state more efficiently; evaluate this against the need to make status immediately visible.

---

# 10. Contextual actions

Use a three-dot menu at the end of each row.

The menu must be populated from existing functionality and permission rules.

Potential actions, only where already supported:

- View organisation.
- Edit organisation.
- Manage members.
- Manage child organisations.
- View activities.
- Deactivate organisation.

Important:

- Do not expose actions merely because they appear in the mockup.
- Reuse existing permission checks.
- Do not duplicate permission logic in the UI.
- The API must remain the authority for authorisation.
- Confirm destructive actions using the application's existing confirmation pattern.
- Prevent action-menu clicks from also activating row navigation.

On mobile, ensure the menu remains easy to reach and does not overflow the viewport.

---

# 11. Search, filtering and hierarchy interaction rules

Search and filters must operate on a well-defined hierarchy representation.

The coding agent should inspect whether the page receives:

- A nested tree.
- A flat collection with parent IDs.
- A mixture of both.
- Paginated or lazily loaded children.

Do not add a second hierarchy representation without a clear need.

### Recommended filtering behaviour

When a child organisation matches:

- Keep the child visible.
- Keep its ancestors visible as context.
- Expand ancestor branches needed to reveal the match.
- Do not show unrelated sibling branches unless that is existing expected behaviour or a deliberate usability choice.

When a parent matches:

- Keep the parent visible.
- Preserve the ability to expand and inspect its children.
- Do not assume all descendants also match the search.

When a type or status filter is applied:

- Preserve enough ancestor context to understand where each result belongs.
- Decide explicitly how filtered-out parents with matching descendants should be displayed.
- Do not accidentally orphan children visually.

Search and filters should not produce misleading Members or Groups counts. Counts should retain their defined organisation-level meaning, not become counts of only the currently visible filtered rows.

Document these rules in tests.

---

# 12. Responsive design

## Desktop

- Use all directory columns: Organisation, Type, Status, Members, Groups and Actions.
- Keep the Organisation column flexible.
- Keep metadata columns aligned.
- Use compact row heights.
- Avoid excessive whitespace.

## Tablet

- Reduce spacing and column widths.
- Consider hiding or moving less important metadata only if necessary.
- Keep the organisation name and hierarchy visible.
- Preserve both Members and Groups information where practical; if the layout cannot support both, use a deliberate compact presentation rather than silently dropping data.
- Keep contextual actions accessible.

## Mobile

Use a compact row layout rather than shrinking the desktop directory until it becomes unreadable.

Suggested mobile row:

- First line: hierarchy control, logo/acronym and organisation name.
- Second line: type and status.
- Third compact metadata area: Members and Groups counts, with clear labels or accessible icon labels.
- Actions available through an accessible overflow menu.

Requirements:

- No unintended horizontal page scrolling.
- Long organisation names wrap or truncate predictably.
- The full name remains available to assistive technology and through an appropriate detail interaction.
- Indentation is reduced at narrow widths.
- Controls have comfortable touch targets.
- Search and filters wrap or move into a compact filter control.

---

# 13. Light and dark themes

The redesign must use BVBH's established theme tokens and component conventions.

Do not introduce hard-coded colours if the application already provides semantic design tokens.

### Light theme

- Clean white or near-white directory surface.
- Soft neutral separators.
- Dark primary text.
- Muted secondary text.
- Restrained teal accent for active controls and focus.
- Subtle hierarchy connector lines.
- Low-emphasis neutral type labels.
- Clear status labels.
- Consistent logo/acronym surfaces.

### Dark theme

- Use existing dark surface tokens.
- Maintain readable primary and secondary text.
- Ensure connector lines remain visible without becoming prominent.
- Preserve contrast for status labels and focus indicators.
- Avoid bright white borders around every row.
- Ensure logos and acronym fallbacks remain legible.

Test both themes. Do not implement the redesign only for light mode.

---

# 14. Accessibility

Requirements:

- Use semantic list/tree or table semantics appropriate to the actual interaction model.
- Do not claim ARIA tree semantics unless keyboard navigation and tree behaviour are implemented correctly.
- Expand/collapse controls must expose their expanded state.
- Buttons and menus need accessible names.
- Keyboard navigation must work.
- Focus indicators must be visible in both themes.
- Status must be communicated by text as well as colour.
- Member and group icons must not be the only way counts are identified.
- Logo images need appropriate alternative text; decorative fallback icons should be hidden from assistive technology where appropriate.
- Respect reduced-motion preferences if transitions are added.

The agent should follow the accessibility conventions already used in BVBH.

---

# 15. Suggested component responsibilities

Use the existing architecture where possible. The following is a proposed separation, not a requirement to create every file.

## `OrganisationsPage` / `organisations.tsx`

Responsibilities:

- Load or receive organisation data.
- Coordinate page-level state.
- Coordinate search and filters.
- Pass data and callbacks to the directory.
- Handle page-level loading, error and empty states.

Avoid embedding all hierarchy, count, filtering and row-rendering logic in this component.

## `OrganisationDirectoryToolbar`

Responsibilities:

- Search input.
- Type filter.
- Status filter.
- Expand all / Collapse all controls.
- Clear filters, if appropriate.

## `OrganisationTree` or `OrganisationDirectory`

Responsibilities:

- Render the organisation hierarchy.
- Manage or receive expansion state.
- Render directory headers and rows.
- Preserve correct parent-child relationships.

## `OrganisationTreeRow`

Responsibilities:

- Render one organisation row.
- Render hierarchy indentation and expand/collapse control.
- Display the identity mark next to the name.
- Display type, status, Members and Groups.
- Render contextual actions.

## `OrganisationIdentity`

Responsibilities:

- Display logo, acronym, initials or generic fallback.
- Handle image errors and loading.
- Maintain consistent dimensions and accessible labels.

## `OrganisationActionsMenu`

Responsibilities:

- Display only permitted, existing actions.
- Reuse existing permission and action handlers.
- Prevent menu interaction from triggering row navigation.

## Count formatting/helper

If needed, use a small shared formatter for member and group counts. Do not create separate duplicated counting logic in multiple components.

The agent should reuse existing components if equivalent ones already exist. Do not create duplicate components merely to match these proposed names.

---

# 16. Data flow and API considerations

The UI should consume a clear organisation representation that includes, or can efficiently obtain:

- Organisation identity and display name.
- Logo/image URL, if present.
- Acronym/short code, if present.
- Type.
- Status.
- Parent relationship and child organisations.
- Member count.
- Group count.
- Existing permission-derived action availability, if already part of the frontend architecture.

### API principles

1. Reuse existing endpoints and serializers where possible.
2. Do not fetch members or groups individually for every organisation.
3. Avoid N+1 database queries.
4. Prefer efficient aggregate counts.
5. Apply authorisation consistently.
6. Do not expose private membership or group information through counts if current product rules prohibit it.
7. Keep the API as the source of truth for permissions and counts.
8. Add database indexes only if query analysis demonstrates a need.
9. Preserve pagination/lazy loading if the current hierarchy requires it.

### If API changes are necessary

Before implementing them:

- Explain why existing data is insufficient.
- Identify the smallest required response change.
- Define count semantics.
- Check whether a single aggregate query or grouped query can provide the counts.
- Consider query plans and indexes.
- Add API tests for count correctness, access control and performance-sensitive behaviour.
- Avoid introducing a new endpoint if extending an existing response is cleaner and consistent with the API architecture.

---

# 17. Loading, empty and error states

Implement or preserve the following states:

### Loading

- Use the existing skeleton/loading pattern.
- Avoid layout shifts when counts arrive.
- If counts load independently, show placeholders in the Members and Groups columns.

### Empty organisation list

- Show a clear message.
- Explain why the list may be empty if that is known.
- Preserve any existing create-organisation action and its permission rules.

### No search results

- Show “No organisations match your search.”
- Provide a clear way to clear the search/filter.
- Do not display a misleading empty-state message suggesting the user has no organisations.

### Error

- Use existing error handling and retry patterns.
- Do not convert failed count requests into zero counts.
- Make partial failures understandable if the organisation tree loads but counts fail.

### Missing logo/acronym

- Use the fallback identity component.
- Never display a broken image placeholder.

---

# 18. Performance considerations

The tree may become large. Inspect actual data volume and loading patterns.

Requirements:

- Avoid unnecessary full-tree re-renders when one branch expands.
- Avoid repeated recursive transformations on every render where memoisation is useful.
- Keep stable keys for organisation rows.
- Avoid N+1 count requests.
- Avoid fetching all member and group records just to display totals.
- Consider lazy loading children only if the existing API and user experience support it.
- Consider virtualisation only if actual organisation volume and profiling justify it; do not add complexity prematurely.
- Ensure Expand all does not freeze the page for a realistic large hierarchy.

Measure performance before and after if the existing tooling supports it.

---

# 19. Testing plan

First inspect existing tests and identify coverage before adding new tests. Reuse the project's test conventions and avoid duplicate tests.

## 19.1 Component tests

Test:

- Organisation row renders the correct name and type.
- Logo appears when available.
- Acronym appears when no logo exists.
- Initials or generic fallback appear when appropriate.
- Broken image falls back correctly.
- Expand control appears only when children exist.
- Expand/collapse works.
- Parent-child indentation is correct.
- Status is displayed accessibly.
- Members count is displayed correctly.
- Groups count is displayed correctly.
- Unknown/unavailable counts are not shown as zero.
- Action menu displays only permitted actions.
- Action menu does not trigger row navigation.

## 19.2 Hierarchy tests

Test:

- Root organisation with no children.
- Root organisation with children.
- Multiple levels of nesting.
- Several sibling organisations.
- Empty children.
- Deep hierarchy.
- Expand/collapse all.
- Search matching a root.
- Search matching a deeply nested child.
- Ancestor context preserved for child matches.
- Type/status filters preserve hierarchy.
- No orphaned child rows.

## 19.3 Count tests

Test member and group counts independently.

Member-count cases should reflect the agreed domain definition, including applicable membership statuses and direct-versus-descendant rules.

Group-count cases should reflect the agreed association and lifecycle rules, including active/inactive or archived behaviour if applicable.

Also test:

- A genuine zero.
- A missing count.
- A failed count request.
- A user who is not authorised to see a count, if that restriction exists.
- Counts remain organisation-level values while the tree is filtered.

## 19.4 Responsive tests

Verify:

- Desktop shows all six columns.
- Tablet remains readable.
- Mobile displays organisation identity, name, type, status, Members and Groups without horizontal page scrolling.
- Deep indentation does not make names unusable.
- Menus remain within the viewport.

## 19.5 Accessibility tests

Verify:

- Keyboard operation.
- Focus visibility.
- Expand/collapse accessible state.
- Accessible menu names.
- Status is not communicated by colour alone.
- Member and group counts have clear labels.
- Appropriate image alternative text.

## 19.6 API tests, if API changes are required

Test:

- Member aggregate correctness.
- Group aggregate correctness.
- Count semantics for direct versus descendant organisations.
- Authorisation and data visibility.
- Query efficiency and avoidance of N+1 behaviour.
- Existing organisation responses remain backward compatible where required.

---

# 20. Implementation phases

## Phase 1 — Audit and establish current behaviour

1. Inspect the complete relevant frontend implementation.
2. Inspect the relevant API models, associations, serializers, policies and queries.
3. Identify existing hierarchy and expansion logic.
4. Identify existing organisation logo/acronym fields.
5. Identify member-count and group-count sources.
6. Establish direct-versus-descendant count semantics.
7. Identify existing permission rules and reusable UI components.
8. Review current tests and coverage.
9. Produce an audit summary and list of proposed changes.

**Deliverable:** repository investigation report and confirmed implementation approach.

## Phase 2 — Agree data and count semantics

1. Confirm how member counts are defined.
2. Confirm how group counts are defined.
3. Confirm which statuses are included in each count.
4. Confirm whether counts are direct or recursive.
5. Confirm whether counts are visible to all users who can see the organisation.
6. Confirm the best existing API response or efficient aggregate query.
7. Identify any required API changes and justify them.

**Deliverable:** documented data contract and count definitions.

Do not silently choose ambiguous business rules. If the existing code and product rules do not establish the meaning, ask for a decision before implementing that part.

## Phase 3 — Implement organisation identity

1. Reuse or build the organisation identity component.
2. Display logo beside the organisation name.
3. Add acronym/initials fallback.
4. Add generic icon fallback.
5. Handle image loading and errors.
6. Test identity rendering at all hierarchy depths.

**Deliverable:** consistent organisation identity in every row.

## Phase 4 — Implement compact directory and hierarchy

1. Replace repeated organisation cards with compact directory rows.
2. Add aligned Organisation, Type, Status, Members, Groups and Actions columns.
3. Add hierarchy indentation and connector lines.
4. Add expand/collapse controls.
5. Preserve existing navigation and selection behaviour.
6. Add contextual action menus using existing permission rules.
7. Ensure the Members and Groups columns show accurate values or appropriate loading/unavailable states.

**Deliverable:** functional desktop Organisation Explorer.

## Phase 5 — Search and filters

1. Add or adapt search.
2. Add organisation-type filters based on actual type values.
3. Add status filtering based on actual statuses.
4. Add Expand all / Collapse all.
5. Preserve ancestor context for matching descendants.
6. Ensure filters compose correctly.
7. Preserve expansion state appropriately when search is cleared.

**Deliverable:** functional search and filter experience.

## Phase 6 — Responsive layouts

1. Implement tablet layout.
2. Implement mobile row layout.
3. Keep logo/acronym next to the organisation name.
4. Keep Members and Groups counts available on mobile.
5. Reduce indentation appropriately.
6. Verify menus and controls fit within the viewport.
7. Test long organisation names and large counts.

**Deliverable:** responsive Organisation Explorer.

## Phase 7 — Theme and accessibility

1. Apply existing light-theme tokens.
2. Apply existing dark-theme tokens.
3. Verify contrast and status visibility.
4. Implement keyboard interaction and focus states.
5. Verify accessible names and expanded states.
6. Check reduced-motion behaviour if transitions are used.

**Deliverable:** accessible light/dark implementation.

## Phase 8 — Testing, performance and regression

1. Add/update component tests.
2. Add/update hierarchy and filter tests.
3. Add count tests.
4. Add responsive and accessibility tests where supported.
5. Add API tests if API changes were required.
6. Run relevant frontend and API test suites.
7. Run linting, formatting and type checking.
8. Check browser console and network requests.
9. Check for N+1 queries and per-row requests.
10. Verify existing organisation workflows and permissions.

**Deliverable:** tested implementation and regression summary.

## Phase 9 — Final review

Review the completed implementation against the reference and requirements.

Confirm:

- Logo/acronym is immediately beside every organisation name.
- Both Members and Groups columns are present where supported.
- Counts are accurate and have documented semantics.
- The hierarchy remains clear.
- Rows are compact and scannable.
- Search and filters preserve hierarchy context.
- No existing functionality has been lost.
- Light/dark and responsive layouts work.
- No duplicate components or logic were introduced unnecessarily.

**Deliverable:** final screenshots at desktop and mobile sizes, test results and summary of any deviations from this plan.

---

# 21. Acceptance criteria

The work is complete when all applicable criteria are met:

- [ ] The organisation list uses compact directory-style rows rather than separate large cards.
- [ ] Parent-child relationships remain visible through indentation and subtle connector lines.
- [ ] Expand/collapse controls work correctly.
- [ ] Every organisation has a logo or acronym/initials/generic fallback immediately beside its name.
- [ ] Broken images never appear as browser broken-image placeholders.
- [ ] Organisation type is visible.
- [ ] Organisation status is visible and accessible.
- [ ] Members count is displayed accurately, where supported and authorised.
- [ ] Groups count is displayed accurately, where supported and authorised.
- [ ] Member and group count semantics are documented.
- [ ] Unknown counts are not represented as zero.
- [ ] Search works with nested organisations and preserves ancestor context.
- [ ] Type and status filters work together with search.
- [ ] Contextual actions respect existing permissions.
- [ ] Desktop, tablet and mobile layouts are usable.
- [ ] Light and dark themes are supported.
- [ ] Keyboard and screen-reader interactions are usable.
- [ ] No N+1 count requests or unnecessary per-row fetching are introduced.
- [ ] Existing organisation workflows and routes continue to work.
- [ ] Relevant tests, linting and type checks pass.

---

# 22. AI coding-agent prompts

Use the following prompts sequentially. The agent should work in the relevant frontend and API repositories and inspect the actual code before making assumptions.

## Prompt 1 — Repository audit (no implementation yet)

> We want to redesign the BVBH organisation list in `organisations.tsx` as a modern Organisation Explorer: a compact directory-style tree with clear parent-child hierarchy, expand/collapse controls, and aligned columns for Organisation, Type, Status, Members, Groups and Actions.
>
> First inspect the complete relevant frontend implementation and the API code that supplies organisation data. Find existing components, hooks, types, hierarchy logic, image handling, permissions, member associations, group associations, serializers, queries and tests.
>
> A key requirement is that each organisation's logo or acronym/initials appears immediately beside its name in the Organisation column. Another key requirement is to show both the number of Members and the number of Groups for each organisation.
>
> Do not implement anything yet. Report the current architecture, existing reusable components, actual data fields, count sources, count semantics, permissions, test coverage, duplication and potential performance problems. Distinguish confirmed facts from assumptions.

## Prompt 2 — Confirm count semantics and API contract

> Based on the repository audit, determine exactly how the Members and Groups counts should be calculated using the existing BVBH domain model.
>
> Inspect membership statuses, group-to-organisation associations, lifecycle states, permissions and direct-versus-descendant relationships. Do not infer group membership from organisation membership.
>
> Prefer existing response fields or efficient aggregate queries. Avoid per-organisation requests, loading all members/groups into the browser, and N+1 database queries.
>
> If the current code does not establish a business rule, list the unresolved choices and ask for a decision. Do not silently invent semantics.
>
> Propose the smallest safe API/frontend data-contract change, if one is necessary, and tests for count correctness and authorisation.

## Prompt 3 — Implement organisation identity

> Implement or reuse a consistent organisation identity component. In every tree row, the identity must appear immediately beside the organisation name.
>
> Display priority: organisation logo, canonical acronym/short code, derived initials, then generic organisation icon. Handle broken and unavailable images gracefully. Keep dimensions, alignment and styling consistent at every hierarchy depth.
>
> Reuse existing image helpers and design tokens. Do not introduce duplicate image fetching or persist derived acronyms without a separate requirement.
>
> Add tests for logo, acronym, initials, generic fallback and image-error behaviour.

## Prompt 4 — Implement the compact Organisation Explorer

> Replace the existing repeated organisation cards with a compact directory-style tree, preserving all existing organisation workflows and permissions.
>
> Use aligned columns for Organisation, Type, Status, Members, Groups and Actions. The Organisation cell must contain the expand/collapse control, then the logo/acronym immediately beside the organisation name. Use subtle separators, compact rows and subtle hierarchy connector lines.
>
> Preserve the actual parent-child data structure. Do not infer hierarchy from names or types. Keep leaf nodes free of expand controls.
>
> Show accurate Members and Groups counts using the agreed data contract and semantics. Never show unknown counts as zero.
>
> Reuse existing components and permission logic. Do not add actions that are not supported by the current application. Keep row navigation separate from chevron and menu interactions.
>
> Add tests for rendering, hierarchy, row interactions, counts and permissions.

## Prompt 5 — Search, filters and expansion

> Implement search, organisation-type filters, status filters and Expand all/Collapse all using the existing BVBH data model and conventions.
>
> Search should find organisations by name and, if supported, acronym. When a nested organisation matches, preserve and display the ancestor path needed to understand its location. Do not orphan matching children.
>
> Define how parent matches, child matches and filtered-out ancestors behave. Keep counts as organisation-level counts, not counts of visible filtered rows.
>
> Preserve expansion state sensibly when search is cleared. Add tests for combined filters, nested matches, ancestor context and expansion controls.

## Prompt 6 — Responsive layout and themes

> Make the Organisation Explorer responsive across desktop, tablet and mobile. Desktop should show all six columns where space permits. Tablet may compact secondary information. Mobile should use a readable multi-line row, retaining organisation identity beside the name, hierarchy, type, status, Members and Groups counts, and contextual actions.
>
> Avoid unintended horizontal scrolling. Reduce indentation on narrow screens without losing hierarchy clarity.
>
> Use existing BVBH light/dark theme tokens. Do not introduce hard-coded theme colours or a separate visual system.
>
> Test long organisation names, deep hierarchies, large counts and overflow menus at representative viewport widths.

## Prompt 7 — Accessibility and regression review

> Audit the finished Organisation Explorer for accessibility, performance and regressions.
>
> Verify keyboard operation, focus indicators, accessible expand/collapse state, menu labels, image alternatives, status text and clear labels for Members and Groups counts. Use semantic tree/list/table patterns correctly; do not claim ARIA tree behaviour unless its keyboard interaction is implemented.
>
> Check for N+1 queries, per-row API requests, unnecessary re-renders and expensive expand-all behaviour. Run relevant frontend/API tests, linting, formatting and type checks.
>
> Verify existing organisation navigation, creation/editing workflows, membership management and permission restrictions remain intact.
>
> Report test results, performance observations, changed files and any remaining limitations.

---

# 23. Final implementation guidance

This document describes a **suggested implementation**, not an instruction to reproduce the mockup blindly.

The AI coding agent must inspect the complete repositories, identify existing functionality, duplications and inconsistencies, and decide whether each proposed component or change is necessary.

Prefer extending and reusing the existing architecture over creating parallel implementations. Preserve established business rules and permissions. If the current code reveals a better implementation, the agent may adjust the plan, but must explain material deviations.

The visual priorities are:

1. Clear hierarchy.
2. **Logo or acronym immediately beside every organisation name.**
3. Accurate **Members** and **Groups** counts.
4. Compact, readable rows.
5. Consistent organisation type and status.
6. Responsive, accessible interactions.
7. Reuse of existing BVBH architecture and visual conventions.
