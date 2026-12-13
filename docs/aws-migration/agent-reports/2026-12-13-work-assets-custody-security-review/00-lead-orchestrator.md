# Security review: Work Assets page, "With employees" list, custody on the profile, SIM mobile number

- Date: 13 Dec 2026
- Scope: munaxa-work PR #159, branch `claude/project-thread-hsufnz`, commit `1ffd3b3` ("part 5c Assets").
  Read-only review. Nothing was changed in munaxa-work, nothing was merged there, nothing was deployed (Testing is OFF).
- Roles checked against munaxa-identity `main` (`artifacts/work-roles.json`).

## Result

**0 Critical, 0 High, 0 Medium, 2 Low, 5 Info.** The new tenant-wide custody list is acceptable as built.

## What was checked

| Area | Result |
| --- | --- |
| New read `GET /api/v1/assets/custody/open` (query `assets.open-custody`) | **[V]** Behind `assets.custody.read` (handler `permission`, unit test refuses without it). Returns open custody only (`c.state = 'open'`). |
| Tenant isolation | **[V]** Goes through the existing `PostgresCustodyRepository.page()`, whose predicate always starts with `c.tenant_id = $1 and c.deleted_at is null`, on top of the existing row-level security. Same path as the per-asset and per-employment reads. |
| Paging limits | **[V]** `pagedFrom()` caps `pageSize` at 200 and falls back to 50 for malformed values; no unbounded response. |
| Who can call it | **[V]** Only `work-hr-admin` holds any `work:assets:*` grant (asset/category/custody read and manage, assign, return). No other Work role (org admin, HR officer, manager, employee, payroll roles, doctor) holds `assets.custody.read` or `assets.asset.read`. |
| New data exposed | **[V]** The list gives asset id, employment id, issue date, notes and days outstanding. HR admin could already read the same rows one employment at a time (`GET /assets/custody?employmentId=`). The new read adds convenience, not new reach. |
| Mobile number (`asset.mobile_number`) | **[V]** varchar(16) plus DB check `^\+?[0-9]{7,15}$`, same rule in the domain after removing spaces; DTO max 24 before normalising. Visible only with `assets.asset.read` (HR admin). React escapes it on screen. |
| Profile custody section | **[V]** Reads `/assets/custody?employmentId=` (custody read) and each held asset (asset read). Without the grants it shows "Withheld". Employment id comes from the server-loaded employment, not from the URL text. |
| Admin navigation | **[V]** New Settings item "Asset kinds" gated by `assets.category.read`. |
| CI at review time | Product isolation and Standards passed; Lint/Typecheck/Test/Build, Images and Mobile were still running. Tests not run locally. |

## Findings

### L-1 Profile "Holds now" can miss items for a person with a long custody history
`custodyOf()` in `apps/admin/src/employment/record-api.ts` takes one page of 50 rows that mixes open and returned custody,
newest issued first, then splits it on screen. If someone has more than 50 custody rows, an older item still held can fall
off the page and is not shown under "Holds now", with no "more" note. Asset tags are also fetched for at most 20 items (others show a dash).
The clearance section still shows the authoritative open count, so offboarding is not affected.
**Fix:** read open custody with `openOnly=true` (up to 200) for "Holds now", and history as a separate page with "showing X of Y".

### L-2 Boundary test and comments still describe the old rule
`assets-reporting-boundaries.test.ts` ("counts custody across the tenant without publishing a list of it") still passes only because
it checks a list of forbidden names; `openPage` is not one of them. The class comment of `PostgresCustodyRepository` ("nothing here can
enumerate a tenant's custodies at large") and `assets-ports.ts` / the summary comment are now wrong.
**Fix:** reword the test to the new rule and assert it: the only tenant-wide list is `assets.open-custody`; it needs `assets.custody.read`;
it returns open rows only; it is bounded by `pagedFrom` (pageSize 1000 comes back as 200). Update the stale comments.

### Info
- **I-1** Assets board reads at most 5 pages of 200 (1,000 items and 1,000 open custodies) with no note when there are more. Show "first 1,000 of N" if a company ever passes that.
- **I-2** The server does not check that the kind has `has_mobile_number` before accepting a mobile number; any asset can carry one. The screen only offers the field for SIM kinds. Optional: refuse `mobile_number` on other kinds.
- **I-3** Following the module's "unchanged, never cleared" amend rule, a mobile number can be replaced but not removed. Acceptable; note for when a SIM is recycled.
- **I-4** The tenant-wide list includes free-text issue and return notes. Same as the per-employment read; worth telling HR not to put personal remarks in notes.
- **I-5** Mobile number of a company SIM held by a named person is personal-adjacent data. Exposure stays inside HR admin, who already sees personal phone numbers. No change needed.

## Decision on the boundary

The module's earlier "no tenant-wide custody list" rule was a design choice, not a security control that other code relies on: the same
grant already lets the same role read each employment's custody. The owner asked for the "With employees" list. Keeping it behind
`assets.custody.read`, open rows only, paged at 200, is proportionate. The boundary test should change (L-2) so it guards the new rule
instead of passing by accident.

## Handover

Findings sent to the builder thread ("Fix Work issues from today's test"). Reviewer did not merge munaxa-work#159.
