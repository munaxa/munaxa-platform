# Work admin screens: the new-customer walkthrough findings, fixed (29-30 Nov 2026)

**Status: fixed in the repository. munaxa-work#70 merged as `fe536bb`, the Roles screen (munaxa-work#72) as `85164a0`, Add employee login (munaxa-work#75) as `666a758` and the Jordan payroll profile form (munaxa-work#77) as `b68309e`, each with all five CI checks green. Nothing is deployed. AWS, Testing, DNS and secrets are untouched.**

Source: the walkthrough report in [`2026-11-29-work-new-customer-walkthrough/`](../2026-11-29-work-new-customer-walkthrough/) (munaxa-platform#230). This thread covered the admin part:

- C-2: admin write screens.
- H-3: sign-in, access and the header.
- M-2, M-3 and the M-8 audit view.
- L-3, L-5 and L-7.

Sibling threads covered the portals and team leave (munaxa-work#66) and the hardening work (munaxa-work#65). The lead thread owns Identity and the auth files.

Legend: **[V]** verified here (test, build or browser run), **[U]** not verified, **[O]** needs the owner.

## 1. What changed for a customer

| Finding | Now | Evidence |
| --- | --- | --- |
| C-2: an HR admin could look but not do | **[V]** There are write screens for every setup step (listed below). Each form is shown only to someone whose permissions the API accepts. | Browser walk (section 2), admin tests 838/838 |
| H-3: one message for 401 and 403, no name, no sign-out, every menu item shown | **[V]** "You're signed out" and "You don't have access to Payroll" are now different messages. The header shows the person's name and company and has Sign out. The menu shows only the screens the person can open. A `work.mfa_required` answer sends the person to sign in again. | `16-limited-home.png`, `17-limited-payroll-403.png`, `18-signed-out.png` |
| M-2 and M-3: home page and durations | **[V]** The home page greets the person by name and lists the next setup steps. Durations read as days, hours and minutes with correct Arabic plurals. Times show in Amman time. | `01-home-en.png`, `12-home-ar.png`, `shell/format.test.ts` |
| M-8: no record of who saw a national ID | **[V]** Each time a government identifier is shown, a row is written to the new append-only `identifier_disclosure` table. Its trigger refuses update and delete, and row-level security is on. `GET /api/v1/audit/identifier-disclosures` reads it, behind `people.identifier.read-value`. The admin **Audit** screen lists the rows. | `11-audit.png` (8 rows from the walk), API spec 4 tests, migration safety check: 1 new migration |
| L-3: the sidebar was cut off | **[V]** The sidebar scrolls. | Walk step "last nav item visible: true" |
| L-5 and L-7: engineering language and raw codes | **[V]** Notices are reworded for customers in both languages. Job type labels and dates are formatted. | Screens in section 2 |

The write screens cover:

- Company setup: defaults, levels, units, legal registration, positions, and a working week with public holidays.
- People: add a person, then activate them.
- Jobs: create, start, suspend, transfer, set the manager and end.
- Leave:
  - Setup: types and rules, publishing them, applying them to the company, and giving people their days.
  - Requests: raising one on someone's behalf, then approving, rejecting, withdrawing or cancelling it.

## 2. Browser walk as a new customer

I built the admin and the API, then ran them on this machine against Postgres 16. The API connected as `work_app` under row-level security. Sessions were short-lived ES256 tokens from a local test issuer. Playwright then walked from an **empty company** to an **approved leave request**. Each step below was confirmed by the page's own success message and by the API log. **[V]**

1. Company defaults saved.
2. Two levels added: Company and Department.
3. Two units added: Nour Logistics, with Operations under it.
4. Legal registration saved.
5. A position added.
6. Working week saved (Sunday to Thursday) and a public holiday added.
7. Two people added (Lina Khoury, Sara Haddad) and activated.
8. Two jobs created and placed, each with a contract and weekly hours, then started.
9. Sara's manager set.
10. Leave type added and made available, rule added and made available, rule applied to the company, and 14 days given to each person.
11. Leave requested for 7 to 9 December. It was counted as 3 working days.
12. A second HR person approved it. The first HR person could not, because Leave refuses approval by the person who raised the request.
13. Arabic pages render right to left.
14. A person with limited access sees only People and gets a clear no-access page for Payroll. A signed-out visitor sees "You're signed out".

Screenshots: [`screenshots/`](screenshots/).

### Problems the walk found, all fixed in munaxa-work#70

| # | Problem | Fix |
| --- | --- | --- |
| W-1 | Every page with a checkbox crashed on the server. `@munaxa/platform` 1.7.0 `Checkbox` and `Switch` call a hook but lack `'use client'`. | A client wrapper, `apps/admin/src/shell/client-checkbox.tsx`. **The platform package still needs the one-line fix.** |
| W-2 | On the employee record, status, manager, transfer and end changes all posted to `/employments//…`. Names showed as "not resolved" on the leave request, review and requisition pages. All of these read `GET /employments/{id}` as a bare view, but that route returns `{ asOf, employment, assignments }`. | One helper, `shell/employment-snapshot.ts`, used by every reader. Test fixtures now return the real shape. |
| W-3 | Saving on a page under a `loading.tsx` changed nothing visible. In Next 15.5 the server action's redirect back to the same page is dropped when a loading boundary wraps it. The data was written, so a person who saves again creates a duplicate. | Loading skeletons are scoped to read-only pages with route groups `(register)` and `(queue)`. They were removed from the record and request pages, which have forms. The new test `shell/loading-boundaries.test.ts` fails if a page that saves anything sits under a loading boundary. |
| W-4 | Leave codes typed in capitals, such as `ANNUAL` (the form's own example), were refused with a raw pattern error. | Codes are made lowercase with hyphens before sending, and the hint says so. |
| W-5 | A new company could not take any leave. Nothing set a working week, and jobs had no contracted hours. #66 counts leave against the organization calendar, but nothing in the admin created one. | Company setup step 6 adds the working week (Sunday to Thursday by default) and public holidays. The Organization module adds `organization.list-calendars` with `GET /organization/calendars`, and exposes #66's existing query as `GET /organization/working-calendar`, both behind `organization.calendar.read`. The New job form records the contract with its weekly hours, 40 by default. |
| W-6 | The job record showed `full-time` and `2026-11-01`. | It now shows the label and a formatted date. |

## 3. Checks

| Check | Result |
| --- | --- |
| Admin: vitest, typecheck, lint | **[V]** 838/838 pass; typecheck and lint clean |
| Organization module: tests, typecheck, lint | **[V]** All pass, including the new list-calendars test |
| API: unit tests and lint | **[V]** Pass locally. The database-backed specs were skipped here, so CI on #70 covers them. |
| `pnpm standards` (engineering, architecture, localization in 22 catalogues, dependencies, platform parity, migration safety) | **[V]** Clean. Two files that crossed the 150-line budget were split. |
| OpenAPI document | **[V]** Regenerated and current |
| `next build` for the admin | **[V]** Passes |
| CI on munaxa-work#70 | **[V]** All five checks green (lint/typecheck/test/build, images, standards, isolation, mobile); merged `fe536bb` |

## 4. Open items

- **[O] Platform fix:** add `'use client'` to `Checkbox` and `Switch` in `@munaxa/platform`, then remove the admin's wrapper.
- **Follow-up PRs:** done. The Roles screen is section 5, Add employee login section 6.
- **Jordan payroll statutory profile:** done. The API is munaxa-work#74 and the admin form is section 7.
- **Day length:** the admin shows leave in 8-hour days. Leave counts a day as the contracted weekly hours divided by the working days. These agree at the 40-hour default over five days. A job contracted at 45 hours shows "1 day 1 hour" per day. Fix: have the admin show the day count Leave returns.
- **Request page:**
  - It still shows the requester as `user:<id>`.
  - It shows "balance when requested: 0 days" even after 14 days were given.
  - In the walk, the Audit "By" column showed `user:<id>` because the test user had no business profile or job. A real admin with a linked job shows their name.
- **Session cookie size:** a token carrying all 285 Work permissions is about 12 KB, over the browser's 4 KB cookie limit. The walk used an 81-permission HR set. Identity should keep role tokens small, for example by sending roles rather than permissions.
- **[U] Not checked on Testing:** nothing was deployed. These screens reach Testing only through the normal image publish once #70 is on main.

## 5. Addendum, 30 Nov: Roles and access screen (munaxa-work#72)

**[V]** munaxa-work#72 merged as `85164a0`, built on main after munaxa-work#67 (`deb517b`). All five CI checks were green. It changes only the admin app: no API, database or auth files.

- **Roles and access** (`/access`) lists the company's members. Each row shows the name and job title from the member's business profile, their status and their join date, 25 to a page. The menu item appears only for `identity.membership.manage`.
- **One member** (`/access/{membershipId}`) shows the Munaxa Work roles Identity offers, each with **Give role** or **Take away**. Identity judges each change on its own. A role that needs two-step verification says so, and a held role shows the date it was given.
- **Not set up yet:** when the API answers `503 work.role_administration_unavailable`, the page says "Role changes are not available yet" and that nothing is wrong with the person's account. It does not show an error.
- **Refusals in plain words, in English and Arabic:** self-assignment, segregation of duties, last administrator, member not active, account disabled, too many roles and role administration forbidden. A recent sign-in required (`work.reauthentication_required`) shows a link to sign in again, as `work.mfa_required` does.
- **Checks:**
  - **[V]** Admin tests passed 851 of 851, including 13 new route tests. Typecheck, lint and `pnpm standards` were clean.
  - **[U]** Not tried against a live Identity organisation API. Testing needs `IDENTITY_PRODUCT_CREDENTIAL` and Identity's organisation API turned on, which are owner steps from #67.

## 6. Addendum, 30 Nov: Add employee login (munaxa-work#75)

**[V]** munaxa-work#75 merged as `666a758`, on top of the API from munaxa-work#73 (`87011c0`). All five CI checks were green. It changes only the admin app.

- **Job record:** an **Employee login** card for `identity.membership.manage`. It first asks `GET /identity/employments/{id}/login`.
  - **When the job has a login**, the card shows "Signs in as `address`", whether the invitation has been used, and a link to that member's sign-in and roles.
  - **When it has none, and the job hasn't ended**, the card asks for the work email, the name for the greeting (filled in from the person's name) and the email language.
  - Identity emails the person a link to choose their own password. On success the admin lands on the member's page with what happened: invited, reinvited, already invited, exists, or company sign-in.
- **Member page:** the sign-in address and its state. For an unused invitation it offers **Send the invitation again** and **Withdraw invitation**. Withdrawing also ends the membership and the job link.
- **Roles and access list:** each member's sign-in address, read from `GET /identity/member-sign-ins`, with unused invitations flagged.
- **Refusals:** every refusal in the #73 contract has its own sentence in English and Arabic, including:
  - `login_unavailable`, with deliberately neutral wording;
  - `login_in_use_elsewhere`;
  - `login_daily_limit`;
  - `invited_recently`.
- **Checks:**
  - **[V]** Admin tests passed 872 of 872, with 30 new ones. Typecheck, lint and `pnpm standards` were clean.
  - **[U]** Not tried against a live Identity.

## 7. Addendum, 30 Nov: Jordan payroll profile form (munaxa-work#77)

**[V]** munaxa-work#77 merged as `b68309e`, on top of the statutory profile API from munaxa-work#74 (`2d1c5a5`). All five CI checks were green. This closes the open item where payroll applied the default profile to everyone.

- **The page:** `/employment/{id}/payroll-profile`, linked from the job record for `payroll.read-result` or `payroll.manage`.
  - **Nothing recorded:** the page says the default applies (resident Jordanian, private sector, personal exemption only), which can only over-withhold.
  - **A recorded profile:** the page shows its version and when it was saved.
- **The form, for `payroll.manage`:**
  - **Income tax:** residency, nationality, family-status certificate, dependants claim and share, dependants living in Jordan.
  - **Documented costs and disability:** employee, spouse and up to three children, plus the disability exemption.
  - **Social Security:** category, hazardous occupation, reported contribution wage and the 2009 ceiling.
- **Amounts and versions:**
  - Amounts are typed in dinars, Arabic digits included, and sent as exact fils strings.
  - Each save sends the version it read, so a save over somebody else's is refused (409) rather than replacing it.
  - Runs already calculated keep the version they used.
- **Access:** readers see the status with a read-only note. A session without two-step verification is asked to sign in again.
- **Checks:**
  - **[V]** Admin tests passed 890 of 890, with 18 new ones. Typecheck, lint and `pnpm standards` were clean.
  - **[U]** Not tried against a live API. Nothing is deployed.
