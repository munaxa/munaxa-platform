# Munaxa Work: walkthrough as a brand-new customer (29 Nov 2026)

Requested by Tamer (29 Nov 2026): walk through Munaxa Work as a new customer company starting from
scratch, the same way as the School walkthrough, and report what the application needs. Report
only. No product code was changed, nothing was deployed, AWS was not touched, nothing was pushed.

Labels: **[V]** verified by doing it, **[C]** confirmed by reading the code, **[U]** not verified.
Findings that touch sign-in or account creation are marked **(auth)**.

## In plain words

We played a new Jordanian customer, **Nour Logistics** (organisation key `nour-logistics`): Lina
Khoury (owner and HR), Omar Saleh (operations manager), and two drivers, Sara Nasser and Yousef
Hamdan. A second company, **Jasmine Trading**, was used to check that companies cannot see each
other.

The engine underneath Work is solid and safe: companies are properly walled off from each other,
sign-out really ends the session, a Sunday-to-Thursday week is counted correctly for leave, and
names must be entered in Arabic and English. But today **a customer cannot use Work on its own**:

1. **The company cannot add its own staff.** Every login must be made by a Munaxa engineer with a
   database script. Work's own "invite" button records an invitation that is never sent and can
   never be accepted. [V]
2. **There is nothing to click.** The HR screens only display data (no "Add", "Save" or "Approve"
   button anywhere). The employee and manager portals are a logo and a "Continue" button that does
   nothing. The mobile app says "Screens arrive in Phase 19.1". Everything we set up was done by
   sending raw API requests, which a customer cannot do. [V]
3. **The HR administrator cannot be given the access the job needs.** The only Work roles that
   exist are labelled "Testing only". If you give a person two of them, the sign-in "ticket" becomes
   too big for the browser and the person is silently shown "You are not signed in". [V]

Fix those three first. After that: managers can see and approve leave for the whole company (not
only their team), Work administrators are never asked for two-step verification, and there are no
emails, no file storage and no Jordanian payroll rules.

Compared with the earlier Work audits (23-26 Nov): MW-011 (no write screens), MW-013 (no
self-service), MW-012 (token size), MW-017 (approvals not routed), MW-022 (MFA), MW-010 (Jordan
payroll), MW-014/015 (files, notifications) and MW-025/026 (headers, audit) are **all still open**.
MW-003 is done only for Testing. New in this pass: C-1 (staff onboarding dead end), H-2 (silent
sign-out), H-3 (misleading "not signed in"), H-4 (manager scope, verified), M-1, M-4 and others below.

**Totals: 3 Critical, 6 High, 8 Medium, 7 Low (24 findings).**

## How this was tested

- Commits tested: **munaxa-work `60065ed`**, **munaxa-identity `04d429f`**, **munaxa-platform
  `79e7fa6`** (shared `@munaxa/*` packages built from source and packed), munaxa-control `5c88e86`
  (read only), munaxa website `9a48a95` (read only).
- Local Postgres 16 and Redis. Identity on `localhost:4100`. Work API `:3000`, Work admin `:3001`,
  employee portal `:3002`, manager portal `:3003` (production builds, `next start`). A small local
  proxy on `localhost:8080` stands in for the Testing load balancer: `/api/auth/*` to Identity,
  `/api/v1/*` to the Work API, everything else to the admin, exactly as the Testing stack routes
  `work.test.munaxa.com`.
- Configured like Testing: `NODE_ENV=development` locally, ES256 tokens, session check with
  Identity (`introspect`), `MFA_POLICY=privileged` with Testing's privileged list (Control roles
  only), licensing `NONE` (Control not running, so subscription gating was not exercised).
- A headless browser (Playwright) signed in as Lina, Omar and Sara. Screenshots in
  [`screenshots/`](screenshots/). Because the screens cannot write anything, setup steps were done
  through the API with each person's real Identity session token.
- Accounts and passwords are local throwaway values. The full local recipe is in
  `/home/claude/munaxa-work-walkthrough-notes.md` (outside the repositories).

## The journey, step by step

| # | Step (as the customer) | What happened | Result |
|---|---|---|---|
| 1 | Find Munaxa Work on munaxa.com | Product page with a "Contact us" form. No price, trial or demo. Several features listed that do not exist (M-6). | Sales-led only |
| 2 | Munaxa sets up the company | Operator: create Lina's Munaxa account and the organisation (script), seed Work roles, assign a role, restart Identity, bootstrap the Work tenant (script with the organisation id typed twice). Control link not exercised. | Works, ~5 engineer steps (H-1) |
| 3 | Lina opens Work | Sent to "Sign in to Munaxa". Must type the organisation key `nour-logistics`. Page does not say "Work". | Works (M-7) |
| 4 | Lina signs in with two roles (org admin + HR) | Sign-in succeeds at Identity, but back in Work: "You are not signed in". The session cookie was 5,174 bytes; the browser dropped it. | **Blocked** (C-3, H-2) |
| 5 | Lina signs in with one role | First page: a list of 17 modules. No company name, no "Hello Lina", no sign-out, no setup guide. "This portal reads; it writes nothing." | Works, confusing ([02](screenshots/02-admin-first-dashboard.png)) |
| 6 | Set up company structure | No button to add anything. Via API: levels, company, two departments, legal entity (JO, JOD), three positions, a Sunday-Thursday calendar, Arabic as default language. The Organization page then showed them. | API only (C-2) ([03](screenshots/03-organization-read-only.png)) |
| 7 | Open People, Leave, Payroll... | Lina (org admin role) is told "The register could not be read. You may not be signed in yet" / "No principal is authenticated: this deployment has no Platform authentication adapter". She is signed in; she lacks the permission. | Misleading (H-3) ([04](screenshots/04-people-misleading-signed-out.png)) |
| 8 | Add four employees | Via API, after an operator switched Lina to the "HR records officer" role: people (with national ID), employments, reporting lines. **Placing them in a department failed** ("No such organization unit"): the HR role cannot see departments. | Partly blocked (C-3) |
| 9 | Give staff a login | Work invitation created (201) but no email was sent, and accepting it fails (401 "No tenant resolved"). An engineer had to create each Munaxa account and choose its password; Lina then admitted each person by a raw account id she cannot see anywhere. | **Blocked** (C-1) |
| 10 | Leave set-up | Leave type and policy published, 14 days given to everyone. First leave request refused with `leave.rejection.request_covers_no_working_date` until an attendance policy was published and a work schedule built and assigned to each person. | Works after hidden steps (M-1) |
| 11 | Sara asks for leave | No screen. Via API: 403 "Requires leave.request". The employee role only holds "own" permissions that no route checks. | **Blocked** (C-2) |
| 12 | HR files it for her; Omar approves | Sunday 6 to Saturday 12 Dec counted as **5 working days**, Friday and Saturday excluded as rest days. Omar approved it (API). | Works (API only) |
| 13 | Omar's view | Omar sees every leave request in the company and every person, and approved Lina's leave although she is not in his team. Approval chain had no steps. | Wrong scope (H-4) ([09](screenshots/09-manager-leave-register.png)) |
| 14 | Sara on her phone | Employee portal: logo, one sentence, a "Continue" button that does nothing. In the admin she sees the full HR menu and "not signed in" messages. | **Nothing to use** (C-2) ([07](screenshots/07-employee-in-admin-phone.png), [08](screenshots/08-employee-portal-placeholder.png)) |
| 15 | Arabic | Admin content switches to Arabic and right-to-left nicely; dates/codes stay raw, the company's chosen default (Arabic) is ignored, portals have no Arabic. | Mostly works (M-2, M-3) ([05](screenshots/05-arabic-organization.png)) |
| 16 | Second company (Jasmine Trading) | Sees 0 people; Nour ids answer 404; forcing Nour's tenant id answers 401. | **Isolated** (good) |

## Findings, most important first

### Critical

**C-1. A company cannot add its own staff (auth, account creation).** [V][C]
- Work's invite: `POST /api/v1/identity/invitations` answered 201, but **no message is sent**
  (Identity outbox empty, Work notifications are `RecordingNotificationPort`, nothing delivers).
  Accepting it as Sara: `POST /identity/invitations/{id}/acceptance` answered
  **401 "No tenant resolved for this principal"**: you must already be a member to accept an
  invitation to become a member. Even past that, acceptance requires the token's email, and Work
  never receives one (`apps/api/src/identity/platform-token-authentication.ts:106` "`email` is left
  absent"; Identity tokens carry no `email` claim, verified by decoding Lina's token).
- Identity has no account administration for Work. The School-style invite
  (`POST /api/auth/oidc/accounts`, identity#38/#39) only works for an **OIDC client** bound to an
  organisation; Work does not sign in through OIDC (it reads Identity's shared `__Host-mx_session`
  cookie), so it has no client id or secret to call it with.
- What actually worked: an engineer ran `bootstrap-account.mjs` for Omar, Sara and Yousef,
  **choosing their passwords**, then gave Lina each account's `sub`, and Lina admitted them with
  `POST /identity/members {platformUserId}`. `GET /identity/members` lists people only by ids
  (no name or email), so HR cannot tell who is who.
- Why it matters: every hire, replacement and leaver needs a Munaxa engineer; a 200-person
  logistics company cannot onboard itself, and engineers knowing staff passwords is a security risk.
- Suggested fix: one "Add employee login" action in Work that (a) creates or invites the Munaxa
  account in the company's organisation through an Identity service API (reuse the identity#38
  invite logic behind a Work service credential, no password chosen by anyone, the emailed link
  sets the password and marks the address checked), (b) admits the membership and links it to the
  employment in the same step. Accept an invitation by its token for a not-yet-member, matched to
  the Identity account's checked email (add `email`/`email_verified` to the access token or to
  introspection). Show name and email in the member list.
- Repos: **work, identity** (and platform `@munaxa/auth` if a claim is added).

**C-2. There is nothing a customer can click: read-only admin, empty portals, no self-service.** [V][C]
- Admin: on all 17 module pages the only button is the sidebar collapse; home page says "This
  portal reads; it writes nothing." (`apps/admin`, tests assert no forms). Still MW-011.
- Employee and manager portals are placeholders (`apps/employee-portal/src/app/page.tsx`,
  `apps/manager-portal/src/app/page.tsx`; "Continue" does nothing, verified). They are not even in
  the Testing stack: only `work-api` and `work-admin` exist in
  `munaxa-platform/infra/aws/stack/services.tf`.
- Mobile: `apps/mobile/lib/main.dart` shows "Bootstrapped. Screens arrive in Phase 19.1."; Android
  folder only, no iOS.
- Self-service is impossible even through the API: Sara (employee role) got **403 "Requires
  leave.request"** for her own leave and 403 on reading her own leave, payslips, documents. The
  `*-own` permissions are declared but enforced nowhere (`packages/modules/leave/src/application/
  leave-permissions.ts:36-40`, comments in letters, performance, attendance say the same). Still MW-013.
- Why it matters: the product cannot be sold or piloted; every task needs an engineer with curl.
- Suggested fix: in this order: write screens for org setup, people/employment, leave and
  approvals; then an employee portal (my leave, my payslip, my profile) and manager portal (my team,
  approve), with server-side "own"/"my team" checks resolved from the linked employment
  (`identity` employment link already exists). Add both portals to the Testing stack.
- Repos: **work, platform** (infra for the portals).

**C-3. The HR administrator cannot be given the access the job needs (auth).** [V][C]
- Identity defines only `work-staging-*` (2) and `work-testing-*` (8) roles; the Testing ones are
  refused in production by design (`munaxa-identity/apps/api/scripts/work-roles.mjs:109-124`). A
  real customer has **no production role** at all.
- One person holding two personas does not fit: org admin + HR officer gave a 5,174-byte session
  cookie; the browser dropped it and Work showed "You are not signed in" (H-2). Still MW-012.
- The personas do not fit real jobs: the HR records officer cannot place an employee in a
  department (`POST /employments/{id}/assignments` answered **404 "No such organization unit"**
  because the role holds no `organization.unit.read`); the org admin cannot read people. In our
  run nobody could put Sara in the Operations department.
- The organisation's own admin cannot assign roles: role changes are operator SQL/CLI plus an
  Identity restart and a cache flush (L-2).
- Suggested fix: decide the grant transport first (MW-012: resolve grants server-side from a role
  reference or via introspection, not every grant in the cookie), then ship production roles
  (HR administrator, HR officer, payroll, manager, employee) with the cross-module reads each needs,
  and a Work screen where the company admin assigns them.
- Repos: **identity, platform, work**.

### High

**H-1. Bringing on a new company is an engineering job: about 5 operator steps, plus 2-3 per employee.** [V][C] (auth, account creation)
Steps run here, in order: (1) `bootstrap-account.mjs --organisation nour-logistics` with the
database owner URL and a password file; (2) `seed-work-roles.mjs` (and `--testing-personas` to get
any usable role); (3) assign the role (`bootstrap-account --role` or `operator-cli role-assign`) and
**restart Identity** (the script prints "RESTART IDENTITY BEFORE THESE ROLES TAKE EFFECT");
(4) `scripts/bootstrap-tenant.mjs` with the database owner URL, `--issuer`, the organisation UUID
twice and the owner's `sub`; (5) in Control, create the customer, link the tenant sighting and
start a subscription [C, not run]. Per employee: create the account (operator picks the password),
assign a role, pass the `sub` to HR. Better than School: no per-customer configuration or restart
of Work. Suggested fix: one "New Work customer" action in Control (or an operator command) that does
1-4 in one guarded transaction, plus C-1 for staff. Repos: **identity, work, control**.

**H-2. Two roles, and the person is silently signed out (auth).** [V]
Identity accepted the password and set a 5,174-byte `__Host-mx_session` cookie; browsers refuse
cookies over 4,096 bytes, so the admin showed "You are not signed in" with a sign-in button that
loops. Nothing tells the person or the operator why. Suggested fix: Identity refuses (or warns at
role assignment) when a token would exceed the limit and shows a clear message; long-term MW-012.
Repos: **identity, platform**.

**H-3. Signed-in people are told they are not signed in; no name, company or sign-out.** [V] (auth)
Lina, signed in but lacking a permission, sees "The register could not be read. You may not be
signed in yet" (People) and "No principal is authenticated: this deployment has no Platform
authentication adapter, so every business read answers 401" (Leave, Attendance, Recruitment)
([screenshot 04](screenshots/04-people-misleading-signed-out.png)). A 403 is shown as a sign-in
problem. The header shows no person, no company and **no sign-out control** (0 found on any page);
Identity's logout is a POST nobody links to. The full HR menu is shown to employees too
([07](screenshots/07-employee-in-admin-phone.png)). Suggested fix: distinguish 401 from 403 ("You
don't have access to Leave. Ask your HR administrator."), show name and company, add sign-out
(POST `/api/auth/logout`), hide menu items the person cannot open. Repo: **work**.

**H-4. Managers see and approve leave for the whole company.** [V]
Omar (manager role, two direct reports recorded with `POST /employments/{id}/manager`) listed all
3 leave requests including the HR lead's, **approved Lina's leave (not his team) with 201**, and
reads every person. `GET /leave/requests/{id}/approval-chain` returned `"steps": []`: approvals are
not routed to the line manager. Still MW-017. Why it matters: privacy (who is on leave, sick) and
wrong approvals. Suggested fix: route leave through Workflow to the reporting line, and scope
manager reads and decisions to their reports server-side. Repo: **work**.

**H-5. Work administrators are never asked for two-step verification (auth).** [V][C]
Lina's token: `amr: ["password"]`, `mfa: false`, and every Work call succeeded. Testing's
`mfa_privileged_roles` lists only Control roles (`infra/aws/stack/envs/nonprod.tfvars:127-128`) and
Work reads `mfa` but never requires it. HR data includes national IDs and salaries. Still MW-022.
Suggested fix: add the Work admin, HR, payroll roles to `MFA_PRIVILEGED_ROLES`, and have Work refuse
sensitive permissions (people identifiers, compensation, payroll, member admin) without `mfa: true`.
Repos: **identity, platform (infra), work**.

**H-6. No emails, no file storage, no Jordanian payroll rules.** [C][V]
Notifications are recorded and never delivered (`apps/api/src/workflow/workflow.composition.ts:93`
`RecordingNotificationPort`); leave approval produced no message. Documents use
`storageUnavailable` (`apps/api/src/documents/documents.composition.ts:32`): no contract or ID copy
can be stored. Payroll uses `noCountryRules` (`apps/api/src/payroll/payroll.composition.ts:95`) and
`packages/country-packs/src/index.ts` exports nothing: no social security, income tax or end of
service. Still MW-010/014/015. Suggested fix: wire the platform notifications and S3 storage
adapters; build the Jordan pack from verified sources with a Jordanian payroll specialist.
Repos: **work, platform**.

### Medium

| ID | Finding | Evidence | Fix (repo) |
|---|---|---|---|
| M-1 | Leave needs hidden steps: until an **attendance policy is published** and a work schedule is built and assigned to each employee, every request fails with the raw code `leave.rejection.request_covers_no_working_date`. The Organization calendar (Sunday-Thursday, holidays) is not used by leave or attendance; holidays exist only as per-employee roster entries. | [V] API run; [C] `attendance/.../expectation-resolution.ts:62-64,174` | One "working week and public holidays" setting per legal entity that leave and attendance both use; default schedule for new employees; clear message naming the missing step. (work) |
| M-2 | Raw data on screens: leave register shows employment UUIDs instead of names and "2400 min" instead of "5 days"; "As at: 2026-11-29T21:05:44.585Z" (garbled in Arabic); settings show `gregorian`, `western`, `ar`; errors are keys. | [V] [09](screenshots/09-manager-leave-register.png), [05](screenshots/05-arabic-organization.png) | Resolve names, show days, format dates as dd/mm/yyyy, translate codes. (work) |
| M-3 | Arabic: the company's default language (set to Arabic) is ignored, admin opens in English; Arabic is a `?lang=ar` URL choice; `<html>` stays `dir="ltr" lang="en"` in Arabic (screen readers); the portals have no Arabic. Content RTL itself looks good. | [V] | Use tenant/member preference, set `dir`/`lang` on `<html>`, localise portals. (work) |
| M-4 | Admitting a member accepts an invented account id (201, a dangling membership) and answers **500** for an account that is a member of another Work tenant (unique key `workforce_user_platform_user_id_key`), which also reveals that the account exists elsewhere. (account creation) | [V] `POST /identity/members` | Verify the account with Identity and its organisation before admitting; 409/422 with a neutral message, never 500. (work, identity) |
| M-5 | No security headers on the admin (no CSP, X-Frame-Options/frame-ancestors, HSTS) and `X-Powered-By: Express` on the API; no rate limit on the Work API (300 quick requests all answered). | [V] `curl -D -` | Helmet-style headers on API, `headers()` in `next.config.mjs`; per-IP and per-user limits (`@munaxa/security`). (work) |
| M-6 | Website (Contact-us mode, `workLaunchingSoon: false`) promises expense claims, e-signature, payslip self-service, reports/exports, "SSO with MFA standard" and "privacy mode"; none exist in Work today. | [C] `munaxa/apps/web/src/app/(work)/work/page.tsx` | Keep "launching soon" or trim the copy to what ships. (website) |
| M-7 | Staff must type the organisation key (`nour-logistics`) on a page that does not mention Work; drivers will not know it. (auth) | [V] [01](screenshots/01-sign-in-page.png) | Carry the organisation from the Work host or remember it; show "Munaxa Work" on the page. (identity, work) |
| M-8 | No audit view for HR: who read a national ID, who changed a salary. Disclosures go only to logs; the only audit route is per document. Still MW-026. | [C] OpenAPI has only `/documents/{id}/audit` | Queryable audit ledger and an admin screen. (work) |

### Low

| ID | Finding |
|---|---|
| L-1 | `bootstrap-account.mjs` prints "That `sub` is the value Munaxa Work needs: pnpm db:bootstrap --platform-user-id …", but the guard now also needs `--platform-tenant-id`, `--confirm-organisation` and `--issuer`; its header says later accounts are created "through permission-gated admin routes", which do not exist. [V] (identity) |
| L-2 | No operator command to remove a role; role changes need an Identity restart (in-process role cache) and up to 60 s Redis permission cache. A removal we made only took effect after both. [V] (identity) |
| L-3 | Desktop sidebar is cut off at the bottom at 1366x860 ("Letters", "Workflow configuration" hidden) [V]; whether it scrolls was not checked [U]. (work) |
| L-4 | Password reset email is English-only plain text. [V] (identity) |
| L-5 | Developer language on customer screens: "Munaxa Platform authenticates you, and Munaxa Work reads what it vouches for", "WHAT LEAVE DOES NOT HOLD", ADR numbers in the employee portal. [V] (work) |
| L-6 | A Work session token is issued for two audiences (`aud: ["munaxa-work","munaxa-control"]`). Control checks its own grants, so low risk, but one token per product is safer. [V] (identity, platform infra) |
| L-7 | Every person stays "Draft" after creation with no visible way to activate; meaning unclear. [V][U] (work) |

## What worked well

- **Company isolation held** [V]: Jasmine Trading saw 0 people; Nour person and employment ids
  answered 404; sending Nour's tenant id in `X-Munaxa-Tenant` answered 401; an unsigned
  (`alg: none`) token answered 401.
- **Employees cannot read others** [V]: Sara got 403 on people, employments, members, leave,
  compensation, documents, attendance.
- **Separation of duties** [V]: the time-and-leave officer could raise but not approve
  (403 "Requires leave.approve").
- **Sign-out really ends access** [V]: the token was refused 6 s after `/api/auth/logout`
  (introspection, 5 s cache). Login from a foreign origin refused (403). Cookies are `__Host-`,
  `Secure`, `HttpOnly`, `SameSite`.
- **Jordan basics** [V]: Sunday-Thursday schedule counted 5 working days with Friday and Saturday
  as rest; legal entity JO with JOD (3 decimals); names required in Arabic and English;
  `Asia/Amman` time zone.
- **Sensitive data withheld** [V]: Omar sees names but "Some fields are hidden because of your
  permissions"; no national ID shown.
- **Layout** [V]: admin at 390 px has no sideways scroll and a menu button
  ([06](screenshots/06-admin-phone-390.png)); Arabic content is right-to-left and readable.
- No per-customer configuration change or Work restart is needed (unlike School's sign-in clients).
- Password reset worked end to end through the email outbox.

## Not covered

Payroll runs, compensation, recruitment, onboarding, performance, documents and letters (no
storage), Control running (subscription, tenant link, licence gating; read only), real email
delivery (no transport locally; outbox only), Mailpit (not installed, Docker unavailable), the
Flutter app on a device (no SDK; code read only), Microsoft/Google company sign-in, two-step
enrolment for Work users (not required by policy, see H-5), API load, and anything on AWS Testing.

## Recommended order of work

1. **C-3 + H-2:** decide how grants travel (MW-012), then real production roles with a Work screen
   to assign them. Without this nobody can be given a working HR role.
2. **C-1 + M-4:** "Add employee login" in Work that creates/invites the Munaxa account, admits and
   links it in one step; fix invitation acceptance.
3. **C-2:** write screens for org setup, people, leave and approvals; then the employee and manager
   portals with real "own" and "my team" checks.
4. **H-3, H-4, H-5:** clear access messages and sign-out; team-scoped managers and routed approvals;
   two-step verification for admins.
5. **H-1:** one operator or Control action for a new customer.
6. **H-6:** notifications, file storage, then the Jordan payroll pack with a specialist.
7. **M-1, M-2, M-3, M-7:** one working-week/holiday setting, readable screens, Arabic by default,
   simpler sign-in.

## Reproduction notes (local only)

- GitHub Packages refuses the session token, so `@munaxa/*` was built from munaxa-platform
  `79e7fa6`, packed to `/home/claude/walkthrough-local/tarballs/`, and installed in munaxa-work and
  munaxa-identity with temporary `pnpm.overrides`; both `package.json` and lockfiles were restored
  with `git checkout`. Work locks `@munaxa/auth` 2.4.1 and platform 1.6.1; the source gave 2.5.0 and
  1.7.0, which worked.
- Identity needs `IDENTITY_SIGNING_SECRET` even with ES256, and must run under `env -i`.
  `PLATFORM_AUTH_PUBLIC_KEYS` must be single-quoted when an env file is sourced by bash.
- The leave flow needs a **published** attendance policy (M-1).
- Full recipe, ports and helper scripts: `/home/claude/munaxa-work-walkthrough-notes.md`.
