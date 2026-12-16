# Security review: employee photos across the Work admin website (munaxa-work#176)

- Date: 16 Dec 2026
- PR: [munaxa-work#176](https://github.com/munaxa/munaxa-work/pull/176), branch `claude/project-thread-nneic6`, head `ecbbb78`
- Builder thread: "Show employee photos across Work website"
- Reviewer: independent thread "Review employee photos security" (read-only on the code; does not merge work#176)
- Earlier photo review: [2026-12-03-work-employee-photo-security-review](../2026-12-03-work-employee-photo-security-review/)

## Result

**0 Critical, 0 High, 0 Medium, 2 Low, 5 Info.** Nothing blocks merge. No screen shows a photo, or
reveals that someone has a photo, to a reader who could not already get it.

## What changed

The admin portal now reads the People register (`GET /people?page=N&size=100`, up to 10 pages, as the
signed-in user) once per request (`React.cache`) to map person to `people-photo.<id>` reference, and
draws `<img src="/people/{personId}/photo?v=...">` in the avatar on the Employees list, org chart,
attendance overview, compensation, letters, onboarding, every `JobName`/`PersonName` row and the top
bar search. No new API endpoint.

## Checks

| Question | Evidence | Verdict |
| --- | --- | --- |
| Who can read the photo map | `people.search` needs `people.person.read` (`packages/modules/people/src/application/people-queries.ts:61`); the image needs the same (`photo.use-case.ts:98`), with no record-level scope on either | [V] The map gives nothing the reader could not already fetch one by one |
| Managers, stand-ins, doctor, salary viewer, employee | Identity `artifacts/work-roles.json` (identity `7d090d1`): `work:people:person:read` held only by org-admin, hr-admin, hr-officer, payroll-admin, payroll-approver, extra-letters, extra-assets, extra-punch-fixes. Not by work-manager, company-doctor, salary-viewer, employee, extra-announcements | [V] For them `/people` answers 403, so `apiRead` returns undefined (`apps/admin/src/shell/api-request.ts:161-165`). The map is empty and they keep initials as before. Approver stand-in cover runs inside the API only, so the portal map is unaffected |
| Jobs without a name | `pictureOf` sets a photo only when the job has a name (`apps/admin/src/shell/choices.ts:148-157`, `:195`, `:270`); `directory-data.ts:71`; chart only for a named head (`organization/chart.tsx:124-136`). Employment attaches `personName` only for `people.person.read` (`employment-views.ts:26-29`) | [V] Consistent and slightly stricter than needed |
| Top bar search | `jobHit`/`personHit` use `PersonView.photoDocumentId` from the reader's own `/people` search (`apps/admin/src/shell/people-search.ts:97`) | [V] No widening |
| Cross-user caching | `photoReferences = cache(...)` (`person-photos.ts:28`) is React's per-request cache in server components. `apiOutcome` fetch is `cache: 'no-store'` with per-request token and tenant headers (`api-request.ts:138`). The photo route is `force-dynamic` (`route.ts:18`) and answers `no-store` + `nosniff` (`api-file.ts:45-46`). The map goes into no client component (chart, sections, letters, onboarding boards are server components) | [V] No shared cache between users or tenants. The `?v=` parameter is ignored by the route, so it cannot select another person's bytes |
| Tenant isolation | Tenant header and token per request (`api-request.ts` `headersFor`); People queries run in the tenant's unit of work | [V] |
| Tests / CI | `apps/admin/src/shell/person-photos.test.tsx` covers name gating, the no-photos option, the img address and Arabic initials. CI at `ecbbb78`: Product isolation and Standards passed; Lint/Test/Build, Mobile and Images were still running at review time | [V]/[U] |

## Findings

### L-1 Low: the register is read in full on every page render

`apps/admin/src/shell/person-photos.ts:28-41`. Every render of a page that uses `jobPeople`,
`completeJobs`, the Employees directory or the org chart makes up to 10 *sequential*
`/people?size=100` reads, each with a names lookup, just to learn which people have a picture.

- It adds latency and database load to the page, bounded at 10 reads per request.
- When the reader also holds `people.person.read-sensitive` (and has passed two-step), each page
  pulls date of birth, gender and similar fields for up to 1,000 people into the portal's server
  memory (`people-queries.ts:68`). They are never rendered, but this is more data than the photo
  needs (data minimisation).
- Photos stop silently after 1,000 people (functional).

[R] Optional: add a narrow People read that returns only person id to photo reference, or accept as is.

### L-2 Low: every face is a separate uncached request against the reader's API budget

`apps/admin/src/shell/person-avatar.tsx:79` and `api-file.ts:45`. Each visible avatar is one
`no-store` request through the portal to the API, counted in the per-person limit of 1,000 a minute
(`packages/config/src/environment.ts:205`). A 100-row list costs about 100 photo calls plus about 12
data calls on *every* view, so quick back-and-forth navigation by a busy HR user could reach 429.
`loading="lazy"` softens it.

[R] Optional: because the address is versioned (`?v=<photo id>`), the route could answer
`private, max-age=300`. That relaxes the 3 Dec `no-store` choice (photo stays in that browser's
cache for a few minutes), so it is the builder's/owner's call.

### Info

- I-1: No new endpoint, no permission change, no role change.
- I-2: `JobPerson.personId` is now kept for jobs without a name; it is already in the
  `EmploymentView` answer the reader received and is not printed.
- I-3: The `?v=` value is ignored server-side; it only busts browser state.
- I-4: The search result `<img>` is not lazy; at most a handful of hits, no issue.
- I-5: A reader with `people.person.read` can see every photo in the tenant (unchanged since
  work#106); there is no unit or team scope on photos. This is the existing design, not new here.

## Status

Findings sent to the builder thread. No fix required for merge. If the builder changes L-1 or L-2,
a re-review file is added to this folder.

## Re-check at `03d17ad` (16 Dec 2026)

The builder accepted L-1 and L-2 as they are. The new head `03d17ad` is a lint-only refactor
(`jobPersonOf` in `shell/choices.ts`, `HeadAvatar` in `organization/chart.tsx`, `Whose` in
`compensation/sections.tsx`). [V] Same rule: a photo is set only when the job has a name
(`name === undefined ? undefined : photos.get(personId)`), and the chart draws a face only for a
named head. Result unchanged: **0 Critical, 0 High, 0 Medium, 2 Low (accepted), 5 Info.**
