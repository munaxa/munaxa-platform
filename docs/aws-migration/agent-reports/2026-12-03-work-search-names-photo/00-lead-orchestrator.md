# Work admin: people search, names instead of IDs, searchable manager, employee photo, new Employees list

Date: 3 Dec 2026. Thread: "Add Work search and show names, not IDs". PR: munaxa-work#106, **MERGED** as `a011785` (squash, 3 Dec 13:14 UTC), all CI green.
Nothing deployed by this thread; the Testing thread pins Work images at main.

## Owner asks (Tamer, 3 Dec, while testing Work admin in Testing)

1. "Add a global search bar, which search first/last name, employee number, …etc"
2. "In their job the organizational unit is uid and the position also displayed uids, and in identity person also"
3. "Add search inside drop down menu for assign manager"
4. "In employees, add user image in his profile, also use attached to redecorate the view, employee name then comma employee number" (reference screenshot; ideas only, nothing copied)

## What was built [V]

| Ask | Change |
| --- | --- |
| 1 | The top bar search now finds people as well as screens: first or last name (English or Arabic), employee number, external employee number, person number, or an exact email. It uses People's `GET /people?term=` (`contactValue=` for an email) and Employment's `GET /employments?term=`, as the signed-in person, so the API decides who can be found. A result opens the person's current job; somebody with no job opens their person page. Server action `apps/admin/src/shell/people-search.ts`. |
| 2 | The job record names the department and the position (from `GET /organization/units` and `/organization/positions`, 100 each) and names every manager on the reporting lines, including past ones (before, every line showed today's manager). The Identity section links to the person's details instead of showing a short identifier. The "short reference" notice shows only where a name could not be read. |
| 3 | Choosing a manager is a searchable list (the design system's `Combobox`), filtering by name or employee number, and posts the same `managerEmploymentId` field. |
| 4a | Employee photo. People keeps the picture itself in new table `person_photo` (migration `20261203120000_person_photo`): one row per person, replaced in place, JPEG or PNG at most 1 MB, type checked from the first bytes, check constraints, forced tenant row-level security. `POST /people/{personId}/photo/file` needs `people.person.manage`; the body is read only after authentication, at most 1 MB, 30 s, 4 at once. `GET /people/{personId}/photo/file` needs `people.person.read`, answers 404 otherwise, and the admin passes it on with `nosniff`, no-store and a sandbox CSP. The person's existing `photoDocumentId` names it as `people-photo.<id>`. Document storage is not used because Testing runs without it. Upload form on the person page; the picture shows on the person page, the job record and the Employees list. Admin server-action body limit raised to 2 MB for the upload. |
| 4b | Employees list restyled: photo (or initials), "Name, employee number" with the position beneath, department, start date, status, total, and a search over name, person number and employee number. The job record title also reads "Name, employee number". |

Not added: email on the list. The register read carries no contact details and the list deliberately shows none (a list is often left open on a shared screen); adding it would need one extra read per person. [R] Ask if wanted.

## Tests [V]

- Admin: `people-search.test.ts`, `employee-table.test.tsx`, updated `record-api.test.ts` and `record.test.tsx` (names in English and Arabic, fallback with notice).
- People: `person-photo.test.ts`, `people-photo.test.ts` (pipeline: store, replace, refuse, permissions, tenant), `people-photo.integration.test.ts` (PostgreSQL: one row per person, RLS, check constraint).
- CI on munaxa-work#106: see the PR checks.

## Security review

Independent review of the photo part (thread "Review Work employee photo security", report munaxa-platform#329): 0 Critical, 0 High, 2 Medium, 5 Low. Fixes came as munaxa-work#107 and were merged into #106 before it merged:
- M-1: replacing or removing an uploaded picture through `PATCH /people/{id}/photo` now deletes the stored bytes.
- M-2: JPEG EXIF/XMP/IPTC/comments and PNG text/eXIf/tIME chunks are stripped before storing (JPEG orientation kept); a file whose structure cannot be walked is refused.
- L-5: hand-written `people-photo.` references are refused; only a UUID is accepted.
Open Lows [R]: check the permission before taking an upload slot, an early 413 for the photo path in the upload body guard, and a pixel-size limit.

## After merge

- Testing: Tamer asked (13:09 UTC) to merge all PRs and include everything before Testing restarts; the Testing thread was told the merge commit. New migration `20261203120000_person_photo` runs with the next Work deploy.
- The merge under the standing rule was first refused by the auto-mode classifier at 12:47; Tamer's 13:09 message was the go-ahead.
