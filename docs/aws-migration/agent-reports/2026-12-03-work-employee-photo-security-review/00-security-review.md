# Work employee photo: security and privacy review

- Date: 3 Dec 2026
- Scope: munaxa/munaxa-work#106 head `f902fe8` (employee photo upload and read, `person_photo` table, admin route and server action). The search, names-instead-of-IDs and Employees list parts of #106 were read only where they show the photo.
- Fixes: munaxa/munaxa-work#107 (`c9eb090`), opened into #106's branch. #106 itself is not merged by this review; its author thread handles it.
- Nothing deployed. Testing not touched.

## Result

**0 Critical, 0 High, 2 Medium (both fixed in work#107), 5 Low (1 fixed).**

| ID | Severity | Finding | Status |
| --- | --- | --- | --- |
| M-1 | Medium | Removing the photo leaves the picture stored | Fixed in work#107 [V] |
| M-2 | Medium | Photo metadata (GPS, device, time, names) kept and served | Fixed in work#107 [V] |
| L-1 | Low | Any signed-in caller can hold the 4 upload slots before the permission check | Open [R] |
| L-2 | Low | Admin server actions now accept 2 MB bodies, all of them | Open, accepted parity with leave L-4 |
| L-3 | Low | No early `Content-Length` 413 for the photo path | Open [R] |
| L-4 | Low | No pixel-size limit (an image bomb can stall an admin's browser tab) | Open [R] |
| L-5 | Low | `people-photo.` reference writable by hand; a malformed one gives a 500 | Fixed in work#107 [V] |

## What holds [V]

- **Tenant isolation.** `person_photo` is under `app_protect_table` (RLS enabled and forced, `using` and `with check` on `tenant_id`), and every query also filters `tenant_id = transaction.tenantId`. The upsert keys on `(tenant_id, person_id)`. A cross-tenant read answers 404 (test `is never read from another tenant`).
- **Who can write.** Upload needs `people.person.manage` (checked by the People dispatcher) and a writable person (merged persons refused). The admin shows the upload form only to holders of that permission; the API decides regardless.
- **Who can read.** The picture needs `people.person.read`, the same as reading the person's register entry. It is not scoped further, which matches the rest of the register: anyone who can read the person's name and number can see their face. Managers and employees without `people.person.read` get 404. There is no self-service read or upload in this PR (employees cannot see or change their own photo yet), which is a product gap, not a security one.
- **No ID enumeration.** The read resolves the photo only through the person record's own `photoDocumentId` and also filters `person_id`, so naming another person's photo id returns nothing. Absent and refused both answer 404. Path IDs pass `ParseUUIDPipe` (API) and `isRequestId` (admin).
- **Type checks and stored XSS.** Only `image/jpeg` and `image/png` are accepted, by declared type and by first bytes, and the database check constraint repeats both the type list and the 1 MB size. SVG, HTML and PDF are refused. The served `Content-Type` is the stored type, never the caller's.
- **Serving.** The API sends `nosniff`, `default-src 'none'` CSP, `CORP same-origin`, `no-store`. The admin route passes only PDF/JPEG/PNG through, with `nosniff`, `default-src 'none'; sandbox`, `no-store`, `no-referrer`, and answers 404 for anything else. The avatar is a plain `<img>` (no Next image cache), with the photo id in the query string so a new picture is a new address.
- **Body reading, parity with leave M-1.** The body is read in the controller after authentication, rate limits and guards, capped at 1 MB while reading, 30 s timeout, 4 at once, closed on error. Express does not parse `image/*` bodies, so nothing is buffered before the route.
- **Audit.** The upload raises `personPhotoChanged` in the same transaction as the person update.

## Medium findings

### M-1 Removing the photo leaves the picture stored (fixed)

`PATCH /people/{id}/photo` (existing endpoint, `people.person.manage`) removes or replaces `photoDocumentId`. After #106 that only unlinked the uploaded picture: the row in `person_photo`, bytes included, stayed for ever, unreachable in the app but still in the database and its backups. HR clicking "remove photo" for a leaver, or on request of the employee, would believe it is gone when it is not, which conflicts with data minimisation and erasure duties.

Fix (work#107): when the PATCH replaces or removes a People-held photo, the row is deleted (`delete`, not a soft delete) in the same transaction. Test `is deleted, bytes and all, when the photograph is removed`.

### M-2 Photo metadata kept and served (fixed)

The upload stored the file as sent. A photo taken on a phone carries EXIF: GPS position (often the employee's home), date and time, device make and model, sometimes the owner's name, plus XMP/IPTC and comments; PNGs can carry text chunks. Every holder of `people.person.read` could download it and read those. Earlier reviews treated stored coordinates as Medium (profile review M-1, geofence M-1), so this is rated the same.

Fix (work#107): before storing, JPEG application segments other than JFIF (APP0), ICC colour (APP2) and Adobe (APP14), and comment segments, are dropped; PNG `tEXt`, `zTXt`, `iTXt`, `eXIf` and `tIME` chunks are dropped. The JPEG orientation is read and written back in a minimal EXIF block so portrait photos stay upright. A file whose segments or chunks cannot be walked is refused, which also strengthens the type check beyond the first bytes. Verified with unit tests and with real Pillow-made files: GPS and maker removed, orientation 6 kept, both files still decode [V].

## Low findings

- **L-1 Upload slots before the permission check.** The 4 concurrent read slots are taken before the dispatcher checks `people.person.manage`, so any signed-in user (an employee) can hold them for up to 30 s each and delay HR uploads. Only photo uploads are affected. Same shape as leave N-3. [R] check the permission (a cheap `holds` on the principal) before reading the body.
- **L-2 Server action body limit.** `experimental.serverActions.bodySizeLimit: '2mb'` applies to every admin server action, not only the photo form. Next still checks the origin of server actions, and every action ends in an API call with its own limits. Parity with leave L-4; accepted.
- **L-3 No early 413.** The leave paths get a `Content-Length` check in `file-upload-body.ts` before anything runs; the photo path is not in `uploadPaths`. The controller still stops at 1 MB while reading, so the effect is a slot held a little longer. [R] add `/{prefix}/v1/people/:id/photo/file` with a 1 MB limit.
- **L-4 No pixel-size limit.** A 1 MB PNG can declare tens of thousands of pixels on each side; the server never decodes it, but an admin's browser that renders the avatar may stall. [R] read the width and height from the IHDR / SOF header and refuse, for example, more than 4096 on either side.
- **L-5 Reference writable by hand (fixed).** The PATCH accepted any code, including `people-photo.<anything>`; a non-UUID one made the read query cast text to `uuid` and answer 500, and the admin then showed a broken image. Fix: the PATCH refuses `people-photo.` references (only an upload writes them) and `photoIdOf` accepts only a UUID.

## Not changed

- The integration test for `PersonPhotoRepository.remove` is not added (the SQL is one `delete` with the same tenant filter as the read); the in-memory pipeline test covers the behaviour.
- Tests in this session: the domain tests (7) were run with vitest against the changed `person-photo.ts`; the full workspace could not be installed here because the `@munaxa` GitHub Packages registry needs a token, so the rest relies on work#107's CI.
