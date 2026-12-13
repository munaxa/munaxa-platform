# Security review: Work admin Home and Approvals redesign (munaxa-work#159)

Date: 13 Dec 2026. Reviewer: independent read-only review thread. Not merged or deployed by the reviewer.

Scope: munaxa-work PR #159, branch `claude/project-thread-hsufnz`, commits `354b649` (Approvals page
redesign) and `604785a` (admin Home redesign). The rest of #159 was reviewed separately (assets custody
review, extra-permissions review platform#437).

## Result

**0 Critical, 0 High, 1 Medium, 2 Low, 5 Info.** Fixes sent to the builder thread.

## What was checked and holds [V]

- **Reads are made as the reader.** Every Home and Approvals read goes through `shell/api-request.ts`,
  which forwards the signed-in person's Platform token and selected tenant per request. The admin
  portal holds no service credential. The `holds(profile, ...)` checks on Home only decide which reads
  to attempt; the API checks every read again.
- **Server-side permissions behind each panel.**
  - Away this week: `GET /leave/requests/calendar` (`leave.calendar` query, `leave.read`), approved
    leave only, no reason text (`request-queries.ts`). Home shows name, leave type and dates only.
  - Coming up: `/employments/export` (`employment.export`), `/people/{id}/profile` (`people.person.read`;
    date of birth only with the sensitive-read permission, identifier sections only with the identifier
    permission), `/documents` (document register permission). Home shows only name, what and date: no
    birth year, no masked ID value, no contract number, no document title.
  - Holidays: `/organization/working-calendar`; open positions: `/organization/hierarchy` and
    `/organization/units/{id}/establishment`.
  - People counts: `/employments`, only jobs the reader may read.
  - No salary, payroll amounts or sick-note / doctor details are read by the new code.
- **Tenant isolation.** No tenant id is taken from the URL or the page; the API resolves the tenant from
  the session and the selection header it may refuse. No cross-tenant path added.
- **Approvals lists only the reader's items.** Leave and claim steps come from the existing
  `loadWaiting` reads (doctor, HR, manager queues answered by the API for the caller); Workflow items
  from the existing pending list for the caller. The page drops Workflow items from `loadWaiting` and
  adds them once from `flowItems`, so no duplicates. Opening a row still goes through the existing
  decision screens and their API checks.
- **Failure handling.** Each Home panel is wrapped (`whenHeld` catches, `apiRead` returns undefined); a
  failed or refused panel is left out, the others still render. Links use fixed internal paths.

## Findings

### M-1 Home read fan-out can use up the reader's API budget (Medium, availability)

One Home load runs `occasionsIn` and `comingRows`, each of which reads the full `/employments` list
(`workforceFor`) and up to 1,000 `/people/{id}/profile` reads (`profilesOf`), plus `loadHomeMore`'s own
`/employments` read and one `/establishment` read per organisation unit. The API's per-person limit is
`RATE_LIMIT_USER_PER_MINUTE` = 1,000 by default. In a company of about 450 or more employees a single
Home visit uses the whole minute, and the HR user's next screens are answered 429 "Too many requests".
When the limit is hit mid-way, `may` silently drops profiles, so birthdays and ID expiries go missing.

Fix asked: read the workforce and profiles once and share them between the birthday and coming-dates
parts (reuse the `/employments` read too); cap Home's profile reads (for example 200 people) and show
"see the report for everyone" when cut; cap the per-unit establishment reads.

### L-1 Open positions counted as complete when a unit read failed (Low, integrity)

`openPositions` treats a failed establishment read as 0 vacant, so the figure looks complete when it
is not. Fix asked: if any unit read failed, leave the figure out.

### L-2 Coming up ignores the "some withheld / incomplete" signals (Low, integrity)

`occasionsIn` returns `birthSeen` and `comingRows` returns `complete`, but Home ignores both, so refused
or failed profile and document reads silently shorten the list. Fix asked: say so (same rule as the
reports' "some details withheld" note) or leave those rows out.

### Info

- I-1 Away this week shows blank names for a reader with `leave.read` but no
  `employment.employment.read` (no data exposure; display only).
- I-2 Away today counts by leave type (for example "Sick: 2") are visible to `leave.read` holders, the
  same as the Leave screen; by design.
- I-3 Approvals "Past time limit" counts only Workflow's first page of pending steps.
- I-4 Approvals "Waiting" total adds Workflow's full total to the leave and claim rows read, while the
  list shows only Workflow's first page.
- I-5 Panel visibility on Home follows the session profile's grants; this is a courtesy, the API is the
  only check (verified above).

## Status

Fixes pushed at `948640d`; see [01-re-review.md](01-re-review.md): 0 open C/H/M/L.
