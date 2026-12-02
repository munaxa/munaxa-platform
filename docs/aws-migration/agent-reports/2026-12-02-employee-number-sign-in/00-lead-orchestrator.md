# Employee number sign-in and admin setup codes (Work and School), 2 Dec 2026

Thread "Sign in with employee number". Nothing deployed; Testing needs the owner's yes. **[O]**

## What the owner asked

1. "The employee should log in to the application or mobile via their employment number which is
   connected to their email work or personal, because not all workplaces have emails, the employee
   can enter his organization then employment number and password."
2. Decision card (2 Dec 08:41 UTC): **one-time setup code from the admin** for people with no email
   (3 days, used once; the person chooses their own password; the admin never sees it).
3. "School staff should also sign in like Work, the driver does not have work email or the office
   boy."
4. A screenshot of another HR app's "Connectivity" setting (company and branch set once, then only
   number and password): the apps now keep the organisation after the first sign-in and show it as
   one line with "Change". No branch is needed: a number is unique within its organisation.

## What was built [V]

| Repo | PR | What |
| --- | --- | --- |
| munaxa-identity | #64 | ADR-0015. With an organisation, anything without `@` is that organisation's employee number, mapped to the account's own identifier before Platform's sign-in (same password check, lockout, limits, two-step). Logins with no email (`employee:<id>`, never emailed). Setup code: 8 digits, 72 h, 5 tries, HMAC only, guarded like the two-step reset, 100 per organisation per day. Redeemed in the app (`/api/auth/native/setup-code`) or on the web page. School OIDC routes: add a no-email account by number, and issue its setup code. The id token carries `email` only when there is an address. Migration `20261204090000_identity_employee_numbers`. |
| munaxa-work | #97 | ADR-0083. Admin: "This employee has no email address", employment number on the member page, "Give a setup code" with a one-time handover card. API routes for setup codes and giving older logins the number. Mobile app: organisation, number, password; the organisation is kept after the first sign-in; "First time, or have a setup code from your manager?". |
| munaxa-school | #54 | School ADR-0003. `User.email` nullable (migration `20261202120000_staff_without_email`, DB check: no School password or Firebase link without email). Give app access "No email: signs in with the school and employee number". Users: "Give setup code". Never with a role that runs the school, its money or its people. Sign-in matched by Identity's subject only. Teacher and Driver apps: same number sign-in and kept organisation. |

## Security review [V]

Independent review: [2026-12-02-employee-number-sign-in-security-review](../2026-12-02-employee-number-sign-in-security-review/)
(munaxa-platform#300). First pass 0 Critical, 0 High, 2 Medium, 5 Low; addendum on the fixes and
the School part: 0 Critical/High/Medium remain.

| Finding | Fix |
| --- | --- |
| M-1 privilege not re-checked when a code is redeemed | Re-checked at redeem, fails closed |
| M-2 walking sequential numbers could lock an account | Failures counted per number; past the cap the number no longer reaches the account. Work sends a number only for no-email logins |
| L-1 `employee:` placeholder in emailed reset paths | Skipped |
| L-2 dead code | Removed |
| L-3 flash cookie with the code not cleared | Cleared on the next page |
| L-4 nobody notified on issue | Accepted: no address to notify; every issue is in the audit trail |
| L-5 no-email login with a privileged role | Refused |
| L-6 number cap tuning | Cap is half the lockout, window at least 15 minutes |
| L-7 client prefix match | Exact client match |
| L-8 School setup code from any session | Needs the admin's sign-in within 15 minutes |
| L-9 custom role edits, finance/HR permissions | Extended list; role edits refused while no-email staff hold the role |
| L-10 no actor in Identity's audit | School sends its administrator's id (`requested_by`) |

## Tests [V]

- Identity: full integration suite per file against Postgres 16 and Valkey, all pass; new
  `employee-number.http.integration.test.ts` 15/15.
- Work: API 395/395, admin 908/908, mobile 49/49.
- School: API unit 571/571, database (e2e) 408/408 including `staff-without-email.e2e-spec.ts`
  (7 tests), Flutter 58/58. CI green on all three PRs before merge.

## Merges

All merged by squash after green CI, under the standing merge rule (owner, 2 Dec 13:00 UTC: "Merge all dont wait for me"):

- munaxa-identity#64 → `58a6642`
- munaxa-work#97 → `500dd5f`
- munaxa-school#54 → `dea20fe`
- Security review report munaxa-platform#300 (merged).

## Next [O]

Putting this in Testing needs the owner's yes: Identity's migration, then Work and School
(School's migration `20261202120000_staff_without_email`), with new images and task definitions.
