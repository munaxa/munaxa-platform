# Addendum: re-review of the fixes

**Date:** 2 Dec 2026 · read-only · nothing deployed, Testing stays off

| Pull request | Head reviewed |
| --- | --- |
| munaxa/munaxa-identity#65 | `70f7764` |
| munaxa/munaxa-work#100 | `ced93aa` |

## Result

**0 Critical, 0 High. 1 Medium remains (R-1, what is left of H-1), plus 2 residual Lows.** [V] = read in the code at these heads.

| Finding | Status | What was checked |
| --- | --- | --- |
| H-1 HR attaches own address to a job | **Partly fixed, see R-1** | [V] `employee-logins.on-record.ts`: without `identity.membership.manage`, the address must be a current email contact of the person holding the employment (`people.read-profile`), checked before Identity is asked; refusal `work.login_email_not_on_record`. No-email path: HR can add the login but no longer receives a setup code (below). |
| M-1 HR resets passwords of working employees | **Fixed** | [V] Identity setup-code route back on `administrator()`, and `administers()` returns false for any scope but `administer`; Work setup-code and employee-number routes need `identity.membership.manage`. |
| L-1 checks outside the lock | **Setup-code part fixed; rest accepted** | [V] HR issues no codes, so the redemption gap is gone. Resend and the start of withdraw still check outside the lock; the withdraw role removal is re-checked under the lock, so a racing promotion can at most lose an unused invitation link. Accepted. |
| L-2 zero-role accounts in scope | **Fixed** | [V] `withinScope(..., { holdsEmployeeRole: true })` for resend and withdraw; `withinAddScope` links an existing account for HR only when it is an unused invitation holding nothing but `work-employee`. |
| L-3 HR adds sign-in numbers | **Fixed** | [V] HR refused a number beside an address on add; `PUT .../employee-number` refuses any scope but `administer`. |
| L-4 payroll read covers everyone | **Accepted** | In scope of the owner's F23 ask. |

## R-1 (Medium): the "address on the HR record" check can be met by the same HR officer

`work-hr-officer` and `work-hr-admin` both hold `work:people:contact:manage` [V] (`artifacts/work-roles.json`). So the attack in H-1 still works in two steps: the officer adds their own private address as an email contact on the finance director's record, then gives the login to that address. Both steps are audited and the address stays visible on the record, which is better than before, but nothing stops it and nobody is told. Contact rows carry no "recorded by" (`contact-tables.ts`), and `effective_from` is typed by the caller, so "the contact is old enough" cannot be judged from the row.

**Fix options (author picks one, owner if it changes the flow):**
- Email the organisation's administrators whenever a login is given by someone without `identity.membership.manage`: who gave it, for whose job, to which address. Cheap and catches the misuse after the fact. Recommended minimum.
- Or refuse when the matching contact was created or changed by the same caller (read the People contact event's actor), so a second person must have recorded the address.
- Or HR's login lands as "waiting for an administrator" and the invitation goes out only after an administrator confirms.

## Residual Lows

- **R-2:** HR can add a no-email login for any job without a login; an administrator then issues its code. If the administrator hands the code to the HR officer "to pass on", the officer can use it. Process note for the admin screen: say the code is for the person only.
- **R-3:** withdraw revokes outstanding invitation links before the locked re-check (L-1 remainder). Nuisance only.

Tests added and read [V]: Identity organisation-accounts (no-role resend/withdraw refused, in-use employee link refused), employee-number (HR refused setup code, number beside address, number change, in-use no-email link); Work `employee-logins.hr.spec.ts` (own address and no address on record refused, setup code and number 403), admin login-routes. Not run by this review.
