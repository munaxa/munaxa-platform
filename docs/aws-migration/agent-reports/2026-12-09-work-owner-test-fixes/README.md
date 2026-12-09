# Work fixes from the owner's test, 9 Dec 2026

Requested by Tamer on 9 Dec 2026 at 13:21 UTC: "Stop the test and start fixing all". The fix list had 18 items. Item 7 was dropped by the owner, so 17 were built. Testing is OFF, and nothing here is deployed.

| Repository | Pull request | What |
| --- | --- | --- |
| munaxa-work | [#142](https://github.com/munaxa/munaxa-work/pull/142) | All app, admin, API and database changes |
| munaxa-identity | [#75](https://github.com/munaxa/munaxa-identity/pull/75) | Only HR corrects punches (role grants); setup codes without a second sign-in |
| munaxa-platform | [#402](https://github.com/munaxa/munaxa-platform/pull/402) | Work documents bucket (item 18), and this report |

## What was built, by item

| # | Owner's words, shortened | Fix |
| --- | --- | --- |
| 1, 1b | Claim attachment does not open in the app (approver and owner of the claim) | The app's address builder put `?file=` inside the path as `%3F`. It now splits the query from the path. The website already worked. |
| 2 | A message shows behind the open claim sheet | When a sheet or dialog is open, the app shows its messages in front of it. |
| 3 | Payroll group and pay period shown as long codes | The names are shown. |
| 4, 5 | Dark theme: messages and "See the details" are unreadable | The message colours follow the theme. Buttons on dark cards and brand text buttons have readable contrast. |
| 6 | Attendance "Recalculate" does nothing visible | It says how many days were recalculated and how many could not be. |
| 8 | Missed punches (owner said yes) | Every 5 minutes after 07:00 in the company's time zone, each missed clock-in or clock-out from the last two days is alerted once. The employee gets a push and a Home card. HR officers get a push, and the admin home shows a "Missed punches" count. |
| 9 | Announcements disappear once read; a bell for everyone | Every user has a bell showing unread notices only. Inside are folders (Announcements, Missed punches, and Waiting for me for managers). An announcement Home card stays, and the "All announcements" quick action lists them all, read ones included. Cards have "View more" and a cross to mark one read. |
| 10 | Arabic text of an announcement not shown | Every announcement shows English first and Arabic below it, right to left, in the app, on /me, in push text and in the admin preview. |
| 11 | New employee | National ID is mandatory. The person number is created automatically and hidden. Step 2 has Back. After saving, a card shows what was saved. An admin already signed in with two-step is not asked to sign in again for each setup code. |
| 12 | One employee number | The number HR types (e.g. `axa0123`) is the employee number used to sign in. `EMP-YYYY-NNNNNN` is used only if left empty, and the prefix `EMP-` is reserved. Login pages show the employee number instead of an internal ID. |
| 13 | Attendance menu duplicates the page tabs | Attendance is one menu entry. Its parts, including Clock-in areas, are coloured buttons on the page. |
| 14 | Corrections show "Decided by" as a code | Names are shown and the columns are aligned. |
| 15 | Where HR fixes a punch; only HR (owner said yes) | On the day page, HR adds, changes or removes a punch with a reason. It applies at once, the day recalculates, and history is kept (migration `20261209140000_attendance_direct_correction`). Managers and employees lose correction rights (identity#75). |
| 16 | "Calculate payroll" gives a 500 | A month whose run is waiting for approval reopens that run and recalculates it, and never fails with an error. A second Calculate is refused by name. |
| 17 | Excel report for ONE employee | Every report about people has an "Employee" choice that gives the same columns with only that person's rows, and names the person in the title block. Headcount, joiners and leavers, payroll journal and payroll cost are company or department totals, so they stay without it. |
| 18 | Documents, Letters, Assets: cannot add anything | **Letters:** a New letter form (name, kind, whether employees can ask for it, approval, text in English and Arabic with placeholders, publish now); Publish and Retire; Approve, Turn down and Issue on requests. This makes "Ask for a letter" in the app work. **Assets:** add a kind of item, add an item (ready to hand out), change its state, hand it to an employee, and record the return. **Documents:** add a kind of document (company or employee), then upload a PDF, JPEG or PNG of up to 10 MB for the company or for one employee. |

Not a bug: "self approval not permitted" on payroll approve is separation of duties. The person who calculated a run cannot approve it.

## Deploying (next Testing start)

1. Apply platform#402 (the usual nonprod Approve). This creates the empty `munaxa-nonprod-work-files-229251310592` bucket and gives work-api `DOCUMENTS_STORAGE=s3`. Without it, document upload says file storage is not switched on.
2. Work at the merge commit of #142. Migrations `20261209140000_attendance_direct_correction` and `20261209160000_attendance_missed_punch_alerts` run through CD.
3. Reseed Work roles and restart Identity, so that only HR corrects.
4. Build a new APK.
5. HR phones must sign in again once, because the HR push flag is set when a phone registers.

## Security review

Reviewed in this thread over the full diff of the three PRs. Result: **0 Critical, 0 High, 0 Medium**.

| Id | Level | Finding | Outcome |
| --- | --- | --- | --- |
| M-1 | Medium (fixed) | The admin server posts document files to the address the upload slot names. A wrong address could have made it post to any host (SSRF). | Fixed in `3a8fa4c`: only `https://` Amazon S3 hosts, with no port and no user info; tested. |
| L-1 | Low, accepted | The HR missed-punch push goes to phones registered while the person held `attendance.correct.direct`. Someone who loses HR rights keeps getting the count (not names) until the phone registers again. | Accepted: a count only. It refreshes on the next sign-in. |
| L-2 | Low, accepted | Setup codes: an admin session signed in with two-step no longer re-confirms per code. A password-only session confirms once and is covered for the window. | The owner's decision ("Dont ask to second login for admin"). Every code is still emailed to the admins. |
| L-3 | Low, accepted | Server action bodies may be 11 MB (was 2 MB), for document uploads. | Admin pages are behind sign-in, and the API enforces its own limits. |
| L-4 | Low, accepted | A document's type is the type the browser declares. The presigned upload fixes that content type, so a file is served from S3 as that type and never from a Munaxa origin. | Accepted. |
| I-1 | Info | `app_missed_punch_due_tenants()` is SECURITY DEFINER, owned by the NOLOGIN role `work_missed_punch_scheduler`, and returns only tenant ids. Each tenant then runs in its own context through the licence gate (same pattern as announcements, ADR-0097). | - |
| I-2 | Info | A typed employee number is checked by pattern (`[A-Za-z0-9._/-]`, 1-64 characters) and is unique per company. `EMP-` is reserved for generated numbers. | - |
| I-3 | Info | The one-employee report checks the id as a UUID, reads the person with the reader's own sign-in (refused means the whole report is refused), and filters after reads the reader could already make. | - |
| I-4 | Info | The Letters, Assets and Documents forms only call existing API writes. Each form shows only for its permission, and the API checks again. A letter showing salary still needs `letter.include-salary` to issue. | - |

## Checks

CI on each PR: lint, typecheck, tests, build, Mobile (flutter analyze and test), Standards and OpenAPI for Work; verify for Identity; Terraform tests for the platform. See each PR's checks.
