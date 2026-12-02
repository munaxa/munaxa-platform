# Security review: staff sign-in with an employee number, logins with no email, setup codes

**Date:** 2 Dec 2026 · **Type:** independent, read-only code review · **Nothing deployed, nothing changed in AWS**

| Pull request | Head reviewed | Scope |
| --- | --- | --- |
| munaxa/munaxa-identity#64 (ADR-0015) | `bdb914d` | number sign-in, logins with no email, setup codes, migration `20261204090000_identity_employee_numbers` |
| munaxa/munaxa-work#97 (ADR-0083) | `e8f747f` | Work API routes, admin screen, Flutter mobile app |

Requested by the thread "Sign in with employee number", which fixes findings before merge.

## Result

**0 Critical, 0 High, 2 Medium, 5 Low.** [V] = read in the code at the heads above.

The design holds up on the main questions:

- **No account enumeration through sign-in.** [V] A number nobody holds becomes `employee-number:<typed>`, which Platform's `LoginService` treats as an unknown account: same dummy hash check, same answer, and Platform locks unknown identifiers exactly like known ones (`packages/platform/auth/src/login.ts`), so the lockout is not an oracle. Both known and well-formed unknown numbers do the same single database lookup.
- **One lockout per account.** [V] A known number is mapped to the account's own identifier before `LoginService`, so the address path and the number path share one failure counter and one two-step check. No extra password guesses are gained by switching between them.
- **Tenant isolation.** [V] Unique partial index on `(tenant_id, employee_number_normalized)`, lookups only through `prisma.withTenant(...)` with `tenantId` in the `where`, and sign-in without an organisation never looks up a number (`auth.service.ts` `signInWithoutOrganisation`). The same number in two organisations is two accounts.
- **The no-email identifier is never emailed.** [V] `employee:<id>` contains no `@`; `sendEmail` refuses any recipient without `@`; `email_verified_at` is never set for it; a database check ties the identifier to the row id, requires a number and forbids a linked person (ADR-0010) or a company sign-in. Typing `employee:<id>` at sign-in fails the number shape and becomes an unknown identifier.
- **Setup code strength and handling.** [V] 8 digits from `crypto.randomInt`, only an HMAC kept in the cache, 72 hours, 5 wrong answers then deleted, one live code per person, single use by atomic delete, re-checked against the account on redemption (active, same number, still no address). Issue needs the administration grant, a second factor when the administrator has one, and a fresh reauthentication spent by one request; refused for self, for accounts with an address, for administrators/privileged holders and anyone who lost a role in 30 days; 100 per organisation per day; every issue and refusal audited. Web redemption is behind the browser origin check and both redemption routes are inside the password-reset edge limits.
- **Optional two-step and ADR-0010.** [V] A setup code resets only the password; an enrolled second factor is still asked at sign-in. A number on a linked membership resolves to its address, so the home credential and the scoped `AddressLockout` apply as before. Logins with no email cannot be linked, so they belong to exactly one organisation.
- **Work side.** [V] Both new routes need `identity.membership.manage` (sensitive, second factor); the account is resolved from the caller's own tenant membership, never from a caller-supplied account id; Identity decides again. The mobile app stores only the organisation key and "sign in by number" preference (not secret), never the code or password.

## Findings

### M-1 (Medium): a setup code issued to an ordinary employee still works after that person is made an administrator

`identity: organisation-setup-code.service.ts` refuses a code for a privileged account at **issue** time only. `password-recovery.ts` `redeemSetupCode` re-checks status, number and "no address" but **not** privilege, and nothing withdraws a live code when a role is granted (`withdrawSetupCode` is defined but never called).

Scenario: administrator A asks for a setup code for employee E (no email) and keeps it. Within 72 hours, administrator B makes E an administrator. A redeems the code, chooses E's password and now controls a second administrator account that the audit trail shows B created. This defeats the rule the setup-code design states ("one administrator alone must not be able to take over another's sign-in") and the "second administrator" safeguard of the two-step reset, which looks at who granted the role.

**Fix:** in `redeemSetupCode`, refuse (same `invalid-code` answer) when `OrganisationTwoStepService.privileged(tenantId, userId)` is true; and withdraw any live setup code when a role is granted to, or a number is changed on, a login with no email (wire up `withdrawSetupCode`, or key the code record by user id so it can be deleted). Add an integration test: issue, promote, redeem refused.

### M-2 (Medium): sequential employment numbers make organisation-wide lockout cheap, including for staff who sign in with email

Work gives **every** login the job's employment number (`employee-logins.service.ts` add: "Every login signs in with the organisation and the job's employment number too"), and Work numbers are sequential by design (`EMP-2026-000123`, `employment-number.ts`). Because a number maps to the account's own identifier, failures typed against a number lock the account for its email sign-in too (same Platform counter).

Anyone who knows an organisation's key (shown on the sign-in page and in the app) can walk `EMP-2026-000001…N` with wrong passwords and keep every employee, administrators included, locked for `LOGIN_LOCKOUT` at a time. Per-IP edge limit is 300 sign-in posts per 5 minutes, so a single address can lock about 60 accounts per window at 5 attempts each; a few addresses lock a whole company. Before this change the attacker had to know each email address.

**Fix (pick one or combine):** do not give email logins a number automatically, only when the administrator asks (the "use employment number" action already exists); and/or keep a separate failure counter for the number path (scope = organisation + number), so number-path failures cannot lock the email path; and alert on many distinct numbers failing for one organisation. Owner-visible trade-off, worth a line in ADR-0083.

### L-1 (Low): the emailed-reset flow still processes an `employee:<id>` identifier

`password-recovery.ts` `#process` looks up whatever identifier was typed. Typing `employee:<account id>` on "forgot password" finds the no-email login and issues a Platform reset token (and, for the app path, stores a code) that can never be delivered. Not exploitable for takeover (the code is unreachable and limited to 15 guesses per hour of 10^8), but it creates reset state for an account whose only reset path is the administrator, and may supersede a token the person just got from a setup code. **Fix:** skip non-address identifiers in `#process` and `redeemCode`, as sign-in already does.

### L-2 (Low): `withdrawSetupCode` is dead code; disabling a login leaves its code in the cache

Redemption refuses a disabled login, so this is clean-up only, but the method's comment says it is used for "a removed number, a disabled login". Wire it up (see M-1) or remove it.

### L-3 (Low): Work admin flash cookie with the setup code is not cleared after it is shown

`apps/admin/src/shell/form-result.ts`: the code travels in the `munaxa_work_flash` cookie (httpOnly, secure, SameSite=Lax, 60 s) and `readFlash` does not delete it, so reloading the page within 60 seconds shows the code again. "Shown once" is really "shown for 60 seconds". **Fix:** delete the cookie when a flash with a `handover` is read.

### L-4 (Low, design note): nobody is told when a setup code is issued or used

A login with no email has no inbox, so neither the issue nor the redemption reaches the person. The administrator who asked for the code can redeem it themselves and knows the password until the person resets it. This is inherent in the owner's choice and is audited (`account.setup-code.issued`, `auth.password.reset.requested` with `setup-code-confirmed`); worth surfacing in the Work admin audit view and in the mobile app (for example "Your password was set with a setup code on …" after the next sign-in).

### L-5 (Low): Identity accepts any product role when adding a login with no email

`organisation-accounts.service.ts` `addWithoutEmail` assigns whatever `role` the product sends. Work always sends the employee role, but a future product calling with an administrator role would create an administrator who can never receive a setup code (refused as privileged) and, combined with M-1, makes the ordering issue easier to hit. **Fix:** refuse privileged roles on `without-email` creation, or document that such accounts are set up by Munaxa staff.

## Checks that passed (no finding)

- Database checks: number shape `^[a-z0-9][a-z0-9._/-]{0,63}$`, normalised form equals `lower(btrim(number))`, `employee:` identifier tied to `lower(id)` with no linked person and `identity_source = 'local'`.
- New no-email accounts get an unusable random password hash; nobody can sign in until a code is redeemed.
- Setup-code redemption answers are the same for unknown organisation, unknown number, no code, spent or wrong code; attempts count per typed organisation+number whether or not it exists; a new code resets the attempt count.
- Setup-code issue is refused before any cache claim when reauthentication is missing; the claim makes one confirmation buy one code even under concurrent requests.
- Web pages: organisation values are shape-checked before being reflected; the reset token is in a hidden field, never a URL; `/api/auth/password/setup-code` is in `PASSWORD_ROUTES` (origin check, edge limit).
- `PUT …/employee-number` and the add route use the administrator caller (administration grant + second factor when enrolled), are tenant scoped, audited, and refuse removing the number from a login with no email.
- Mobile: code field uses `oneTimeCode` autofill, passwords obscured, nothing secret persisted.

## Not covered

No tests were run (read-only review of the diffs and surrounding code). Platform's `LoginService` was read at `munaxa-platform` main. Production configuration of `LOGIN_MAX_ATTEMPTS` / `LOGIN_LOCKOUT` was not checked in AWS.
