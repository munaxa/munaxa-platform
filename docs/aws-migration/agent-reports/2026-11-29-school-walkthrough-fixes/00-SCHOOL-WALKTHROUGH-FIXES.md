# School walkthrough fixes and the Testing school switch

Date: 29 Nov 2026 (night). Scope: repository only. **Nothing was changed in AWS. Testing stayed
down.** Requested by the owner on 29 Nov 2026 at 20:47 UTC ("Then yes for that, also fix all
issues founded"). The findings come from
[2026-11-29-school-new-customer-walkthrough](../2026-11-29-school-new-customer-walkthrough/00-SCHOOL-NEW-CUSTOMER-WALKTHROUGH.md).

## Result

- **Findings:** every Critical, High, Medium and Low finding has been fixed in the repositories,
  apart from the items under "Not fixed here". [V]
- **Testing switch (Terraform):** munaxa-platform PR on branch `claude/project-thread-5odvh3`. The
  change is prepared but not applied. Applying it needs the owner's approval click in GitHub. [O]
- **Morning steps:** the owner approves the apply and says when Testing may come up. Claude then
  runs the steps below, tests the result, brings Testing down and reports.

## Pull requests

| PR | What | State |
| --- | --- | --- |
| munaxa-identity#41 `4ba5568` | The customer organisation is created empty (`bootstrap-account.mjs --organisation-only`). Products can ask for two-step verification (`acr_values=mfa`). QR code on setup. Recovery codes can be copied and downloaded. The organisation is not asked twice. | merged |
| munaxa-school#40 `5f90e49` | All remaining School findings (table below) | merged |
| munaxa-platform (this PR) | Testing switch: the school's own organisation, invitations on, new Identity and School images, this report | open |

The earlier fixes stay as they were: C-1 and C-2 (report 2026-11-29-school-c1-c2-fixes) and H-1
(report 2026-11-29-school-one-step-onboarding).

## Findings and fixes

| ID | Fix | Where |
| --- | --- | --- |
| C-1, C-2, H-3 | Logins are connected to records, and staff are invited through Munaxa. A temporary School password is dropped at the first Munaxa sign-in. | earlier: identity#38 to #40, school#36 to #38 |
| H-1 | A new school takes one action in Control. | earlier: identity#42, control#21, school#41 |
| H-2 | School asks Identity once more with `acr_values=mfa`. Identity sets the factor up (after a fresh sign-in if the session is old) or asks for the code, then returns. It tries only once: otherwise School gets `access_denied` / `mfa_required` and shows a clear message. | identity#41, school#40 |
| H-4, M-12 | The top bar fits at 1366, 1280, 1024, 800 and 390 px, in Arabic and English. Checked in headless Chromium: no sideways scroll. | school#40 |
| H-5, M-6 | A setup checklist on the dashboard (`GET /setup/status`). Provisioning creates the school and its main campus. Structure pages pick the only school and campus. | school#40 |
| H-7, M-11 | The activity feed needs `audit:read`. The year badge shows only to year managers. | school#40 |
| M-1, L-9 | Dates are dd/mm/yyyy (en-GB, ar-JO), weeks start on Sunday, and the trend skips Friday and Saturday. | school#40 |
| M-2, L-1 | The header shows the person, role and school names (`/auth/me` profile), not ids or keys. | school#40 |
| M-3 | Admissions ask for the Arabic names of the student and guardian (no longer copied from English), the date of birth and gender. "Admit without fees" gives zero registration and tuition lines and no charge. It counts as a fee change, so schools that need approval still approve it. | school#40 |
| M-4 | One "Fees" entry. The detailed fee items are reached from it, and both pages say which one admissions use. | school#40 |
| M-5 | The teaching-staff box says it does not let them sign in, and points to "Give app access". | school#40 |
| M-7 | "Add KG to Grade 12" button, and grades can be renamed. | school#40 |
| M-9 | An unconfirmed Munaxa email gets its own message, on the web and in the teacher app. | school#40 |
| M-10, L-10 | The login page lists facts: no invented figures and no ISO/GDPR claims. | school#40 |
| M-13 | Integrations explains "not enabled" and offers a retry. | school#40 |
| M-14 (in-app) | Plan features are shown by name. | school#40 |
| M-15, L-4 | QR code on setup. Recovery codes have a copy box and a download. | identity#41 |
| L-2 | "Semesters" used everywhere. | school#40 |
| L-3 | The organisation is not asked again when School already named it. | identity#41 |
| L-5 | Colour names instead of hex codes; field labels. | school#40 |
| L-6 | An announcement can go to one class, the audiences have readable names, and the page says who it reaches. | school#40 |
| L-7, L-8 | Grades can be renamed. The year card counts the real classes and grades. | school#40 |

### Not fixed here

- **H-6 and M-8** (teacher app scope, attendance for own classes only): handled by the teacher app
  work in munaxa-school#39, which is still open.
- **M-7 timetable bulk** (bell-time template, auto-fill), **L-6** whole-grade targeting and
  attachments, and **M-14** website prices and trial: these are product decisions, not defects.
  They need a schema change (grade audience) or marketing content.

## Tests [V]

- **Identity:**
  - CI green on #41.
  - QR encoder pinned bit for bit to an independent encoder (264 texts × 8 masks) and decoded.
  - 5 new OIDC integration tests (`acr_values`).
  - Organisation-only bootstrap integration test.
- **School:**
  - CI green on #40.
  - Locally: identity sign-in unit tests 29 and e2e 13, provision-school e2e 6, dashboard and auth 12.
  - Admissions e2e 5, including a new case for admitting without fees with Arabic names, date of
    birth and gender.
  - New unit tests: `quote.service` 3.
- **Platform (this PR):**
  - `terraform test` 143/143.
  - Python 168 (task guard, D-SSL guard, connector scripts).
  - `check-plan-intent.sh --validate`: 10 declared changes (the tenth is work-api, from main's #234 Work H-5).

## The Testing switch (this PR) [V]

- `identity_oidc_clients`: `school-munaxa-demo` is in organisation `munaxa-test-school` (was
  `munaxa-group`). `school_identity_sign_in` names it too.
- `identity_oidc_invite_clients = ["school-munaxa-demo"]` sets `IDENTITY_OIDC_ACCOUNT_INVITES` and
  `IDENTITY_OIDC_INVITE_CLIENTS`. The variable refuses three cases:
  - a client that is not configured;
  - a shared organisation (Identity refuses one at startup too);
  - no email configuration.
- `school_provision`: `invite_admin` and `reconnect_admin`. The task gets the Identity sign-in
  settings and the client secret, from the same `school-api` secret version the API runs.
- The identity-bootstrap manifest (e1-task-guard and `nonprod.stage-e-tasks.json`) gets the command
  `test-school-organisation`: `bootstrap-account.mjs --organisation munaxa-test-school
  --organisation-name "Munaxa Test School" --organisation-only`.
- New images, all under D-SSL-2026-11 and listed in `dssl-exception.tf`:
  - Identity api `sha256:6c13e5df…` and migrate `sha256:301bda7a…` (`testing-4ba5568`, run
    46313846095).
  - School api `sha256:39caff7e…`, admin `sha256:3d6705e0…` (`-nonprod`) and migrate
    `sha256:bdb7958a…` (`testing-5f90e49`, run 46322203782).
- The D-SSL exception expires on 2026-12-01 at 00:00 UTC, so these steps must run on 30 Nov.
- Expected changes: 10 task definitions replaced (work-api from #234 included). Nothing is created or destroyed, and there is no
  IAM, secret, service or ALB change.

The H-1 thread will later add, on top of this PR, the deployment client `school-nonprod|*`,
`IDENTITY_SIGN_IN_DEPLOYMENT_CLIENT` and `SCHOOL_ONBOARDING`. They are not part of this PR.

## Morning steps (30 Nov 2026)

Owner actions are marked [O]. Claude runs everything else and never shows a secret value.

1. [O] Approve the Terraform apply for this PR in GitHub (one click).
2. [O] Say when Testing may come up.
3. Testing up, with the usual gate. Then Identity migrate and School migrate (the new migrations
   from identity#42 and school#41).
4. Open the operator-secret read window (C-8G). The identity-bootstrap task definition references
   it, even though this command does not read it. Run identity-bootstrap with
   `test-school-organisation`, then close the window.
5. Create the one-run secret `munaxa-nonprod/school-provision/munaxa-demo` inside AWS, holding the
   administrator address the owner confirmed earlier. Run school-provision, which reconnects and
   invites the administrator. Then delete the one-run secret.
6. [O] Open the invitation email, choose a Munaxa password, and set up two-step verification. The
   QR code is now on the page.
7. Claude checks the sign-in to school.test.munaxa.com and invites a test staff member with
   "Give app access". Then it checks the setup checklist, the dates, admissions and announcements.
8. Testing down and verified (nothing running). Then a short report.

## Labels

[V] verified in CI or locally. [O] owner action. Nothing applied, nothing deployed.
