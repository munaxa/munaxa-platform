# HR gives employee logins, HR manager reads payroll (2 Dec 2026)

**Thread:** "Let HR give logins and see payroll". **Owner request (Tamer, relayed):** "You should build
the required to make the application work as supposed", for Work walkthrough findings F5 and F23
([2026-12-02-work-role-walkthrough](../2026-12-02-work-role-walkthrough/)).
**Scope:** local code only. Nothing deployed; Testing stays off until the owner says start.

## Outcome

| Repository | PR | Merged as |
| --- | --- | --- |
| munaxa-identity | #65 (ADR-0016) | `7f36a5f` |
| munaxa-work | #100 (ADR-0083 addendum) | `c95f056` |

### F5: the HR officer and HR manager give a new hire a login

- New Work permission `identity.employee-login.manage` (sensitive: second factor required). The
  production roles `work-hr-admin` and `work-hr-officer` hold it; `work-org-admin` holds it through
  the identity module. The Work catalogue is now 289 permissions.
- Identity accepts the grant as a narrower caller scope (`employee-login`). With it a caller may
  give only `work-employee`, and act only on an account holding no other role in the organisation
  (any product). The role routes, the two-step reset and "use the employment number" stay with the
  administration grant (`identity.membership.manage`).
- Work: a caller without `identity.membership.manage` may invite only an email address already on
  the person's HR record (`403 work.login_email_not_on_record`).
- **Owner decision 2 Dec, "HR gives the code, admins emailed":** HR may give the one-time setup code
  for a no-email login that holds only `work-employee`. It needs the same second factor and fresh
  confirmation as an administrator.
- **Owner decision 2 Dec, "Email admins on every HR login":** each login or setup code given by an
  HR caller emails every active administrator of the product in the organisation. The email is in
  English or Arabic and says who gave it, to which address or number (and name), and for which job
  (Work sends the employment number). It never contains the code or a link. Templates:
  `security.employee-login-given`, `security.setup-code-given`. If fewer administrators are told
  than exist, an `alert: true` log line is written.
- Accepted by the owner: HR can give a new setup code to a no-email employee who already uses their
  login, which resets that password. The admin email is the chosen guard. The employee is not
  emailed (they have no address).

### F23: the HR manager reads payroll

`work-hr-admin` gains `work:payroll:read` and `work:payroll:read-result`, and its role description
now says so. It covers every employee's results, which was accepted in the review (L-4).

## Security review

Independent thread "Review HR login and payroll access security":
[2026-12-02-hr-employee-logins-security-review](../2026-12-02-hr-employee-logins-security-review/).

- First pass: 0 Critical, 1 High, 1 Medium, 4 Low. H-1, M-1, L-2 and L-3 were fixed.
- Re-review: one Medium (R-1) was left: HR can add an address to the record and then invite it.
  It was closed by the owner's admin-email guard.
- Final re-review (identity `26f357f`, work `73b3711`): **0 Critical, 0 High, 0 Medium**. The
  notice cannot be skipped or spoofed, and the job label cannot inject anything into the email.
- Optional Lows:
  - N-1, alert when sends fail: done in `c8fac04`.
  - N-2, use the HR record's name rather than the typed name: open.
  - N-3, a reset employee is not told: accepted by the owner.

## Evidence

- CI green on the merged heads:
  - Identity `verify` on `6abe644` covers lint, typecheck, unit and HTTP integration tests. That
    includes new tests: HR gives a code and the administrator is emailed; no code for a login holding
    another role, for an HR colleague, or on a stale session; and the email text, in both languages
    with escaping.
  - Work `Lint · Typecheck · Test · Build`, Mobile, Standards and Images.
- Two failed CI runs on the way, both fixed:
  - A test assertion was placed in the wrong test (TS2304).
  - A stale-session test reused a session that still had a confirmation on record. The code was
    right; the test was rewritten.

## To roll out (not done)

Re-pin Identity and Work in Testing and re-seed the Work roles (`pnpm db:seed-work-roles`). Until
then the HR officer has no grant and is refused, and administrators work as before. Waiting for the
owner to start Testing.
