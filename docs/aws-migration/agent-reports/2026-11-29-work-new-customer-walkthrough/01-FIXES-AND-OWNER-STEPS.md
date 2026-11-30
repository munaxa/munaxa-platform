# Munaxa Work new-customer walkthrough: fixes and owner steps (29-30 Nov 2026)

Follow-up to [00-WORK-NEW-CUSTOMER-WALKTHROUGH.md](00-WORK-NEW-CUSTOMER-WALKTHROUGH.md). That report found
3 Critical, 6 High, 8 Medium and 7 Low. Tamer asked for all of them to be fixed following best practice.

Everything below is in the repositories only. **Nothing was deployed. AWS, Testing, DNS and secrets were
not touched.** Every PR was merged under the standing rule: all required checks green, no Critical or High
open, and no automatic deploy on merge. Each change that creates accounts or touches sign-in had an
independent security review before it merged. The reviews are in this folder:

- [02-SECURITY-REVIEW-ROLES-GRANTS.md](02-SECURITY-REVIEW-ROLES-GRANTS.md): roles, grants, the cookie guard and two-step verification, with Addendum 1.
- [03-SECURITY-REVIEW-STAFF-ONBOARDING.md](03-SECURITY-REVIEW-STAFF-ONBOARDING.md): staff onboarding and account creation, with Addenda 1 to 4.

## In plain words

A new company can now:

- be created with one operator command;
- let its HR administrator add staff from the Work admin screen, which sends each person an invitation in Arabic and English;
- give people roles from a Roles screen.

Staff set their own password and use the employee portal (`/me`), and managers use the team portal (`/team`).
Managers see and approve leave only for their own team. Work administrators must use two-step verification for
sensitive actions such as pay and national IDs. The session cookie no longer overflows.

None of this is live. It reaches Testing only when Tamer approves the owner steps at the end of this report.

## Findings and where they were fixed

| Finding | Status | Where |
|---|---|---|
| **C-1** Company cannot add its own staff | Fixed | identity#44 `ad02e43` (invitation accounts, bilingual emails, at most 200 a day per organisation); work#73 `87011c0` (`POST /identity/employee-logins`, acceptance before membership); work#75 `666a758` ("Add employee login" screen); platform#242 `1d588fd` (stack variables). Review follow-ups: identity#45 `d95b12c`, work#76 `904402f`, identity#46 `e86abe9`, work#78 `b7764d1`. |
| **C-2** Nothing to click | Fixed, except mobile | work#70 `fe536bb` and work#72 `85164a0` (admin write screens and Roles screen, report `2026-11-29-work-admin-screens`); work#66 `2ac0fb4`, #69, #71 (employee and manager portals, payslip explanation; report `2026-11-29-work-self-service-portals`). The mobile app is not built yet. Native app sign-in now exists in Identity (identity#44), off by default. |
| **C-3** HR admin cannot get the access the job needs | Fixed | identity#43 `ce214ae` (7 production Work roles, organisation role API, grants by introspection, ADR-0009); work#67 `deb517b` (ADR-0081, role administration); platform#234 `f5034a0`. |
| **H-1** About 5 operator steps per company | Fixed | identity#44 `operator-cli work-customer-create` plus Work `db:bootstrap` (runbook `docs/runbooks/new-work-customer.md`). Staff no longer need operator steps. |
| **H-2** Two roles sign the person out silently | Fixed | identity#43 and work#67: grants are no longer in the token, and a cookie over 4,096 bytes is refused with `AUTH_SESSION_TOO_LARGE` instead of being dropped. |
| **H-3** "Not signed in" shown to signed-in people | Fixed | work#70 (report `2026-11-29-work-admin-screens`). |
| **H-4** Managers see and approve company-wide leave | Fixed | work#64 `f390bfa` (`leave.read-team`, `leave.approve-team`); work#66 (my-team leave routes). |
| **H-5** No two-step verification for Work admins | Fixed | identity#43, work#67 (83 sensitive permissions refused with `work.mfa_required` without a second factor), platform#234 (Testing asks the Work roles for a second factor). |
| **H-6** No email, file storage or Jordan payroll rules | Fixed in repo, off by default | work#65 `c37ea81` (Amazon SES and private S3, report `2026-11-29-work-hardening-integrations`); work#68 (Jordan payroll engine, report `2026-11-29-jordan-payroll-engine`, needs Jordanian professional sign-off). |
| **M-1** Leave needs hidden steps | Fixed | work#66 (one organisation working week and holidays). |
| **M-2** Raw data on screens | Fixed | work#70. |
| **M-3** Arabic ignored, wrong `dir`/`lang` | Fixed | work#70; portals in work#66. |
| **M-4** Invented account ids admitted, 500 for another tenant's account | Fixed | work#73 (asks Identity first, neutral 409). |
| **M-5** No security headers, no rate limit | Fixed | work#65. |
| **M-6** Website promises features that do not exist | Fixed in PR, **not merged** | munaxa#274, green. Merging it redeploys munaxa.com, so it needs Tamer's yes. |
| **M-7** Staff must type the organisation key | Fixed | identity#44 (page says "Sign in to Munaxa Work", organisation remembered in `__Host-mx_org`); work#73. |
| **M-8** No audit view for HR | Fixed | work#70 (append-only disclosure ledger and Audit screen). |
| **L-1** Bootstrap script prints the wrong command | Fixed | identity#44. |
| **L-2** No operator command to remove a role | Fixed | identity#43 (`operator-cli role-remove`, and roles change without a restart through the role API). |
| **L-3** Sidebar cut off | Fixed | work#70. |
| **L-4** Password reset email English only | Fixed | identity#44 (reset, invitation and password-changed emails in Arabic and English). |
| **L-5** Developer language on screens | Fixed | work#70. |
| **L-6** One token for two audiences | **Deferred, low risk** | It changes the shared session design for every product. The risk is now low: Work grants are no longer in the token, and the role API is bound to Work by its product credential. It needs its own design decision across Identity, Control, Docs and School. |
| **L-7** Everyone stays "Draft" | Fixed | work#70. |

## Security reviews and what they changed

| Round | PRs reviewed | Result | Fixed in |
|---|---|---|---|
| Review 01 | identity#43, work#67, platform#234 | 1 High, 6 Medium, 5 Low | same PRs before merge; Addendum 1: no Critical, High or Medium |
| Review 02 | identity#44, work#73 | 2 Medium and Lows | same PRs before merge; Addendum 1: no Critical, High or Medium, plus a Medium found outside the diff (P-1: an admin could link their own login to someone else's job) |
| Addendum 2 | identity#45, work#76 (P-1 and Addendum 1 items) | 0 C / 0 H / 0 M / 3 L / 5 Info | identity#46, work#78 |
| Addendum 3 | identity#46, work#78 (first heads) | 0 C / 0 H / 0 M / 3 L / 3 Info (an aborted transaction could still send events; a migration check blind under row-level security; a repeated add after a refusal still gave a role) | same PRs before merge |
| Addendum 4 | identity#46, work#78 (final heads) | 0 C / 0 H / 0 M / 1 L / 2 Info | L-D (operator query could hold table locks) fixed in work#78 with lock, statement and idle timeouts |

Notable hardening from the reviews:

- The organisation role API always requires a second factor, and re-authentication within 5 minutes for privileged grants.
- It refuses self-assignment and the pay segregation-of-duties conflict, and keeps the last-administrator rule under a per-organisation lock.
- A database transaction that Postgres rolled back can no longer report success or send events (affects every Work module, full suite of 6,452 tests passed).
- The daily new-account allowance is spent before Identity checks whether an address is in use elsewhere, so the answers reveal nothing. Re-invitations are limited to 5 per address per day.
- Two organisations' invitations accepted at the same moment cannot both win (advisory lock).
- An administrator cannot link their own login to a job. The database now allows only one live holder per job.

## Owner steps (need Tamer's yes, none done)

Testing stays off until Tamer is free. When Work goes to Testing:

1. **Work product credential.** Create the secret that binds Identity's organisation role API to Work (`IDENTITY_PRODUCT_CREDENTIAL_WORK`), and turn `IDENTITY_ORGANISATION_API` on for the Identity service.
2. **Identity email.** The invitation and reset emails need the Identity email configuration enabled.
3. **New customer command.** `operator-cli work-customer-create` needs `IDENTITY_OPERATOR_DATABASE_URL` for that one run only, using the `identity_operator` role. Then run Work's `db:bootstrap` as the runbook says.
4. **Production two-step key ring.** Production needs its own MFA key ring before any Work admin signs in there.
5. **Testing personas.** The Work Testing personas with sensitive permissions must enrol a second factor.
6. **Grants flip later.** Testing runs with Identity `IDENTITY_TOKEN_PRODUCT_GRANTS=embed` and Work `PLATFORM_AUTH_TOKEN_GRANTS=accept` until 2027-01-31. After Work is live, flip Identity to `omit` and then Work to `refuse`.
7. **Portal images.** ECR repositories `employee-portal` and `manager-portal`, and an image scan without widening the D-SSL exception (report `2026-11-29-work-self-service-portals`).
8. **Website.** munaxa#274 is green. Merging it redeploys munaxa.com.
9. **Other threads' items.** SES and S3 enablement (F-1, F-2 in `2026-11-29-work-hardening-integrations`), the `WORK_CATALOGUE_READ_TOKEN` secret, and Jordanian professional sign-off for the payroll rules (`2026-11-29-jordan-payroll-engine`).
10. **Local databases only.** Any local Identity database migrated at `bb1a8b6`, such as the walkthrough one, still has old function bodies. Reset it rather than re-migrating. This does not affect Testing.

## Not done

- **Mobile app.** It is not built; Identity native sign-in is ready but off.
- **L-6.** One audience per product needs a shared design decision.
- **Review Info items, accepted.** Each one is recorded in review 03, and none gives access:
  - The operator owner command does not take the first-use lock (I-1).
  - Products' OIDC-client invitations have no "elsewhere" check. Only trusted product back ends can reach them (I-5).
  - Within 10 minutes of a successful invitation, a re-add still gives the role even if the address went into use elsewhere. First use of the link is refused, so it grants nothing (I-δ).
  - A double submit by the same member is reported as "a different person" (I-ε).
- **Live check.** Nothing was re-walked end to end on Testing, because Testing is off.

## All PRs in this thread

| PR | Merge |
|---|---|
| munaxa-work#64 | `f390bfa` |
| munaxa-identity#43 | `ce214ae` |
| munaxa-work#67 | `deb517b` |
| munaxa-platform#234 | `f5034a0` |
| munaxa-identity#44 | `ad02e43` |
| munaxa-work#73 | `87011c0` |
| munaxa-platform#242 | `1d588fd` |
| munaxa-identity#45 | `d95b12c` |
| munaxa-work#76 | `904402f` |
| munaxa-identity#46 | `e86abe9` |
| munaxa-work#78 | `b7764d1` |

Related threads' PRs: work#65, #66, #68, #69, #70, #71, #72, #75; platform#235, #238; munaxa#274 (open).
