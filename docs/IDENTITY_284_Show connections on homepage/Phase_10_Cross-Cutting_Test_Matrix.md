# Phase 10 — Cross-Cutting Test Matrix

| Area | Scenario | Expected Result |
|---|---|---|
| Identity | Account has PlayerProfile only | One Player card |
| Identity | Account has CoachProfile only | One Coach card |
| Identity | Account has both profiles | One card with both roles |
| Identity | Multiple active profiles of same role | Still one Account result |
| Eligibility | Unclaimed roster record | Not discoverable |
| Visibility | Public profile | Eligible according to approved rules |
| Visibility | Private profile | Excluded from discovery by recommended MVP rule |
| Privacy | Private location | Never returned |
| Privacy | Contact details | Never returned |
| Friends | Accepted friendship | Appears in My Friends |
| Friends | Pending request | Does not appear as friend |
| Suggestions | One mutual friend | Candidate may appear |
| Suggestions | Multiple mutual friends | Distinct count and higher rank |
| Suggestions | Candidate already friend | Excluded |
| Suggestions | Pending request either direction | Excluded |
| Suggestions | Declined within cooldown | Excluded or non-requestable per approved contract |
| Suggestions | Cancelled request | No decline cooldown |
| Blocks | Viewer blocked target | Excluded |
| Blocks | Target blocked viewer | Excluded |
| Search | Partial name | Matching eligible accounts |
| Search | Slug/username | Matching eligible account |
| Search | SQL wildcard characters | Safely escaped |
| Search | Too-short query | Validation/empty response per contract |
| Search | Role filter | Correct account-level results |
| Pagination | Same query/page | Stable ordering |
| Actions | Add friend | Existing request service and state |
| Actions | Accept received request | Existing friendship accepted |
| Actions | Unfriend | Existing end-friendship service |
| Profile | Click account card | Existing `/profiles/:slug` route |
| Cache | Anonymous public profile | Public cache only for public profile |
| Cache | Viewer relationship | Private no-store |
| Frontend | Logged out | No authenticated social API calls |
| Frontend | Social endpoint failure | Other Home dashboard sections still work |
| Frontend | Rapid search typing | Stale results do not overwrite latest query |
| Frontend | Empty network | Useful empty state |
| Frontend | Mobile | Cards/actions remain usable |