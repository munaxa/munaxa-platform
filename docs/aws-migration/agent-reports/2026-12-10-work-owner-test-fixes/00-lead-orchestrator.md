# Work fixes from the owner's test, 10 Dec 2026

Thread: "Fix Work issues from today's test". Testing ran Work `9956472` + #146, Identity `c720e59` and APK 1.0.26 ([2026-12-10-testing-owner-test](../2026-12-10-testing-owner-test/)). Fixes are in **[munaxa-work#147](https://github.com/munaxa/munaxa-work/pull/147)**. Nothing is deployed. Testing stays off until Tamer says start.

## Evidence

**[V]** I read the Work API CloudWatch logs from 06:30 to 09:45 UTC (read only).
- **500** on `POST /payroll/runs/calculation` (08:26, x2). Error: `A service grant for leave was entered inside another`.
- **500** on `POST /leave/requests` (08:37) and `POST /me/leave/requests` (08:50, x6). Error: `A service grant for attendance was entered inside another`.
- From 1 Dec to 10 Dec, these were the only "entered inside another" errors.
- **409** at 09:00:25 on `POST /identity/members/01a25f28…/employments`. This is the job link; see question 7 below.
- **403** on every `/me/*` call from the app at 09:04 and 09:06. The account had no job linked and no employee role.

## Owner items

| # | Owner wrote | Finding | Outcome |
|---|---|---|---|
| 1 | Punch time 3 hours late | **[V]** The admin `attendance/exact.ts` `instant()` was pinned to UTC, so a 09:00 Amman punch showed as 06:00. | **Fixed.** Times show in the day's own zone (company zone Asia/Amman when none). Payroll, letters, documents, compensation, performance and recruitment instants use Amman too. Workflow (Approvals) is unchanged because the "Redesign the Work admin website" thread owns that screen. |
| 2 | Request a leave for someone doesn't work | **[V]** Two problems. (a) Every leave request answered 500 because of the nested grant (see "Root cause"). (b) Leave never checked that the job was in force. | **Fixed both.** Leave now refuses `employment_not_in_force` for a draft, waiting or ended job, and for dates before the start or after the end. The admin picker lists only jobs in force. Message added in English and Arabic for the website and the app. |
| – | (not reported) Payroll Calculate | **[V]** Payroll calculation answered 500 because of the same nested grant. | **Fixed.** |
| 3 | Balance tab does nothing | **[V]** The menu "Balances" pointed at `/leave#leave-balances`, a section further down the page the reader was already on. | **Fixed.** It now opens its own page, `/leave/balances`. |
| 4 | Employee photo not in the app | **[V]** The photo is admin-only. Reading it needs `people.person.read`, and there is no self-service photo route. | **[O]** This needs a new endpoint and new app screens, so it is a feature. It is on the owner's card. |
| 9 | Person management | No single place exists today. A person's sign-in, roles, job and photo are on three pages. | **[O]** Proposed as a "Manage person" section on the person page. On the owner's card. |

### Root cause of the 500s

Since work#145, Attendance reads the job and the company calendar when it counts expected working days, and it opens its own service grants to do so. Leave calls Attendance under Leave's grant, and Payroll calls Leave under Payroll's grant. The kernel refused any grant opened inside another one, so these calls failed.

The fix (kernel `runWithServiceGrant`):
- An inner grant runs under the open grant **only if the open grant already names every permission the inner one asks for**.
- Any other nesting still throws.
- The outer grants now name the reads they reach:
  - Leave's working-day read: `attendance.read`, `employment.employment.read`, `organization.calendar.read`.
  - Payroll's leave read: those three plus `leave.read`.
- `nested-grants.spec.ts` fails on main and passes with the fix.

## Answers to the owner's questions

5. **Remove a role:** Roles and access › the person › **Take away** next to the held role. This already exists.
6. **Undo employee-number sign-in:** Identity supports removing it (`PUT …/employee-number` with `null`), but Work has no button. **[O]** An Undo button is proposed on the card.
7. **Give a job and open the app:**
   - Open the job › Login › **Add employee login**. If the person has no email, choose "no email" and a setup code is shown. Sign in on the app with munaxa-group, the employee number and the code.
   - The 09:00 link was refused with 409 because that job already had its own login. The admin now says so in plain words.
   - An administrator cannot link their own sign-in to a job. This is by design.
8. **Rehire:** All employees › the person › **Give a job** creates a new job for the same person. An ended job is never reopened (AD-004).
   - Gap: the old login stays linked to the old job, and Roles and access offers no re-link while any link exists. **[O]** A Rehire button that also moves the login is on the card.

## Tests [V]

- Kernel: 167 pass.
- Leave: 140 pass (6 new).
- API: 894 pass (2 new).
- Admin: 1,098 pass (3 new).
- Engineering standards check: clean.
- These ran on a local install with the platform packages linked. CI on #147 is the gate.

## Security review (self, [V] code read)

The change to the kernel grant rule is the security-relevant part.
- It adds no authority. An inner grant may run only if the outer grant already permits everything it asks for.
- The widened outer grants are reads only. Each is opened only inside an operation the pipeline already authorised for the user: `leave.request` and `payroll.calculate`.
- `GrantAwarePermissionChecker` still checks the user's own permission first. Elevation records name the outer module and operation and the real actor.
- Leave now refuses more requests than before (jobs not in force), which tightens access.
- **Result: 0 Critical, 0 High, 0 Medium.**
- Low L-1: the elevation log names the outer grant's module for reads done in an inner module. Accepted, because the stack is still traceable through the correlation id.

## Deploy notes

No migration and no role change. The Work API and admin images are needed. The APK carries one new string and can wait for the next APK.
