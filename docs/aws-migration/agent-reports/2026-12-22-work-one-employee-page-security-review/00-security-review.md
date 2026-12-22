# Independent security review: Work one employee page (munaxa-work#194)

- Date: 22 Dec 2026
- Reviewed: munaxa-work PR #194, branch `claude/project-thread-4zz7gy`, commit `b96787c` (56 files)
- Reviewer: independent review thread; read only. The building thread owns the fixes and the merge.
- Result: **0 Critical, 0 High, 0 Medium, 2 Low, 4 Info.** Nothing blocks the merge.

## Scope

- New People fields `mother_name`, `spouse_name`, `children`, `military_service_code`
  (migration `20261222140000_person_family`, domain `person-family.ts`, DTO, row mapping, views).
- Admin server actions `apps/admin/src/people/personal-actions.ts` (identity, family, document
  numbers withdraw + record, military service, history, languages) and the Personal tab panels.
- Position job description (8,000 characters, `descriptionFrom`) and `revisePosition`.
- `/employment/<id>` now redirects to `/people/<personId>`.
- The one employee page (`app/people/[personId]/page.tsx`, `person-page-data.ts`, tabs).

## What was checked and found sound [V]

1. **Sensitive read.** The four new fields are added only inside `sensitiveFields` in
   `people-views.ts`, so they are returned only when the reader holds
   `people.person.read-sensitive` (profile query, list/search query). The employee's own profile
   (`my-profile.query.ts`) and the data export (`transfer.use-case.ts`) build the view with
   `sensitive: false`, so neither carries them.
2. **Events and logs.** `personDetailsAmended` names the changed fields only, never values (also
   covered by a new test). Cleared fields are named too.
3. **Validation.** DTO: names 0-255, children array max 20, nested `PersonChildBody` (name 1-255,
   civil-date pattern), military code pattern. Domain re-checks: trimmed names, child date not in the
   future, at most 20, code format. Only `name` and `dateOfBirth` of each child are kept
   (`amend-family.ts`), so extra JSON keys cannot be stored. DB `CHECK` keeps `children` a 1-20
   array or null.
4. **Write permission.** `PATCH /people/:id` stays behind `people.person.manage` (command handler),
   with `expectedVersion`; tenant scoping unchanged.
5. **No blank overwrite from the page.** Identity, Family and Military panels are offered only when
   the reader holds `people.person.manage` **and** the sensitive fields were not withheld
   (`mayChange`), so a panel never opens empty and saves blanks over recorded values.
6. **Server actions.** Every action writes through the API as the signed-in person, so the API
   enforces each permission. `personId` goes through `segment`, identifier ids through
   `encodeURIComponent`, document types are limited to an allow-list
   (`social-security-number`, `passport`, `work-permit`, `residence-permit`); the return address
   goes through the existing `safeReturnTo`. Hidden `was.*` fields only decide whether a step is
   sent; tampering with them gains nothing the API would not already allow.
7. **Identifier numbers.** The panel shows `value` only when the API gave it (value right), else
   the masked value. Old numbers are withdrawn, not overwritten.
8. **Job description.** Rendered as text (`<bdi>{job.description}</bdi>`), no
   `dangerouslySetInnerHTML` anywhere in admin; 8,000-character limit in the domain and `maxLength`
   in the text area; stored in the existing `jsonb` column.
9. **Redirect.** `/employment/<id>` first reads the employment as the signed-in person (404 if not
   allowed), then redirects to `/people/<encoded personId>` with a tab from a fixed map. No open
   redirect, no person id leaked to someone who cannot read the job.
10. **Page data.** The job, payroll facts and pay tab use the person's own jobs (from
    `loadManagedJobs`), never an id from the address. Salary history is read only with
    `compensation.salary.read`; payroll profile and bank account only with their read/manage
    rights, and the API still enforces them.
11. **Second job.** The "+ Another job" button is gone while a job is running, matching the API's
    409.

## Findings

### L-1 Identity panel can half-save when the reader lacks the identifier or nationality right

`saveIdentity` runs several API calls in order: `PATCH /people/:id` (needs `people.person.manage`),
then the legal name, then nationality (`people.nationality.manage`), then the national number
(`people.identifier.manage`). The panel is offered on `people.person.manage` alone
(`personal-identity.tsx` `mayChange`). A reader who has the first right but not the others, and
changes nationality or the national number, gets the first steps saved and a refusal for the
rest. No right is bypassed (the API refuses), but the save is partial.

Fix: show the nationality and national-number fields only when the reader holds those rights (or
leave them out of the steps), so one Save never mixes allowed and refused steps.

### L-2 New document number: the old one is withdrawn before the new one is recorded

`identifierSteps` withdraws the number in force and then records the new one, as two separate API
calls. If the second call is refused (for example an expiry before issue, a version conflict, or
a network error), the person is left with no number of that kind in force until HR types it again.
The withdrawn number stays in history, so nothing is lost, and the refusal is shown.

Fix (either): record the new number first and withdraw the old one after it succeeded; or one
People command that replaces a number in one transaction.

### Info

- **I-1 (pre-existing pattern).** The API lets a holder of `people.person.manage` without
  `people.person.read-sensitive` write or clear the sensitive fields blind (as with date of birth
  today). The page does not offer it (finding 5 above). Owner call only if a role ever has manage
  without sensitive read.
- **I-2.** `CreatePositionBody` / `RevisePositionBody.description` is `@IsObject()` without checking
  that `en`/`ar` are strings; a non-string value makes `trim()` throw (500, not 400). Same as the
  existing title handling. Harmless; `@ValidateNested` with `BilingualTextBody` would make it 400.
- **I-3.** The bank account (bank name + IBAN) now also shows on the Personal tab, to the same
  readers who could already see it (`BANK_ACCOUNT_MANAGE`). No new audience.
- **I-4.** CI on `b96787c` was still running when reviewed (Product isolation and Standards
  passed). The PR is behind main.

## Not done

No local run or tests (review by reading the code). No AWS or Testing change.
