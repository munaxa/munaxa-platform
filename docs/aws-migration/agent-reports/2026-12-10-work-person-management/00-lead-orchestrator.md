# Work: app photo, employee-number Undo, Rehire, Manage person (10 Dec 2026)

Thread "Fix Work issues from today's test". The owner's pick on 10 Dec at 10:27 UTC was "All four". This follows the fixes in munaxa-work#147 (report `2026-12-10-work-owner-test-fixes/`).

PR: munaxa-work#149. Not deployed: Testing stays off until the owner says start.

## What the owner asked (10 Dec, 09:34 UTC)

| Owner's item | What was built |
| --- | --- |
| 4. The employee image does not show in the mobile app | Photo in the app |
| 6. After letting a person sign in with their employee number, where is the undo | Undo button |
| 8. How to hire again someone who left | Rehire: the login moves to the new job |
| 9. There should be person management somewhere | "Manage this person" on the person page |

## What was built

### 1. Photo in the app

- **API:** `GET /api/v1/me/profile/photo`, a new People query `people.my-photo`.
  - Permission: `people.read-own`, which the employee role has.
  - Whose photo it is comes from the signed-in membership, resolved on the server, exactly as for "My profile". Nothing in the request names a person, so nobody can read a colleague's photo this way.
  - It answers 404 when HR has added no photo.
- **Profile:** `/me/profile` now carries `hasPhoto`.
- **App (Flutter):** the `OwnAvatar` widget shows the photo on Home, Me and My profile, and shows initials when there is none.
  - The photo is read again with the profile, so a change shows after pull to refresh.
  - It is cleared at sign out.

### 2. Undo for employee-number sign-in

- **API:** `DELETE /api/v1/identity/employments/:employmentId/login/employee-number`.
  - It needs `identity.membership.manage`, the same permission as giving a number. HR officers cannot use it (review of F5, L-3).
  - It calls Identity's existing `PUT accounts/:id/employee-number` with `{employeeNumber: null}`. Identity decides again and audits `account.employee-number.removed`.
- **Admin:** on the job's Login section, "Stop signing in with the employment number (undo)".
  - It shows only for a login that also has an email. A login with no email signs in by its number alone, so Identity refuses (`work.employee_number_required`), and the admin shows a plain message.

### 3. Rehire

- **Identity command `identity.move-login-to-job`:** in one transaction, it detaches the old job's link (reason "Rehired on a new job") and links the new job as the member's main job.
  - Any other main job steps down first.
  - It uses the same guards as linking a job: never the caller's own login (`identity.employment_link_is_caller`), and never onto a job another member holds (`identity.employment_has_another_login`, with the one-holder index covering a race).
  - It refuses a sign-in that has ended (`identity.membership_ended`). In that case a new login is added instead.
  - Permission: `identity.employment-link.manage`.
- **Work API:** `POST /api/v1/identity/employments/:employmentId/login/move-from/:fromEmploymentId`. It first checks with the Employment module that:
  - both jobs belong to the same person;
  - the old job has ended;
  - the new job has not ended.
  
  Otherwise it answers `work.rehire_not_possible`.
- **Admin:** on the new job's page, the card "Their login from before" with the button "Move their login to this job".
  - It replaces "Add employee login" when the person's most recent ended job still has a login.
  - It shows only to a reader who holds both `identity.employment-link.manage` and `identity.employee-login.manage`.
- **Flow for HR:** All employees or the person page, then **Give a job** (or **Hire again**), then open the new job, then **Move their login to this job**.

### 4. Manage this person

- On `/people/[personId]`, a read-only section lists every job the person has had, newest first (at most 10). For each job it shows:
  - the employment number, linked to the job;
  - the job's state;
  - who signs in as that job, with a link to Roles and access;
  - a note when the sign-in is suspended or ended.
- "Give another job" shows while they work here, and "Hire again (give a new job)" with a hint when every job has ended. Both need `employment.employment.manage`.
- The All employees list and the admin Home and Approvals screens were not touched, because the admin redesign thread owns them.

## Checks

| Check | Result |
| --- | --- |
| Identity module tests | 246 passed (4 new tests for moving a login) |
| People tests | 165 passed (3 new tests for "my photo") |
| API tests | 900 passed, 556 skipped (database). New: Undo (3), HR refused Undo, Rehire service (3) |
| Admin tests | 1,114 passed. New: Undo action (2), Undo button visibility, Rehire card (2), Manage person (3) |
| Typecheck, eslint, standards, localization, OpenAPI | clean (OpenAPI regenerated) |
| Mobile | Flutter is not installed in this environment; CI's Mobile job checks it |

## Security self-review: 0 Critical, 0 High, 0 Medium, 2 Low, 2 Info

- **L-1 Roles carry over on rehire.** Moving a login keeps the roles it had. A person who held, for example, an HR role before leaving gets it back on return.
  - Mitigation: the person page shows Roles and access next to each sign-in.
  - Suggestion (not built, needs the owner's yes): remove all roles except work-employee when a login moves.
- **L-2 A suspended sign-in moves suspended.** The move does not reinstate it. The admin reinstates it on Roles and access. This is by design: reinstating is a separate, audited decision.
- **I-1 The photo endpoint only reads.** It uses the same audience port as "My profile", its content type is fixed to the stored type (JPEG or PNG, checked at upload), and it is sent `inline`.
- **I-2 The rehire card reads a bounded number of logins.** It reads at most 5 old jobs' logins per page view, and only for readers who could move one.

No new permission, role, migration or secret.

## Deploy notes (when the owner says start)

- A new APK is needed for the photo.
- No migration, and no roles reseed.
