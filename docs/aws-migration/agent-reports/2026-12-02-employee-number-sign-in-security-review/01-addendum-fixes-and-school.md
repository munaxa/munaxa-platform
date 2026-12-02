# Addendum: re-review of the fixes, and School staff with no email

**Date:** 2 Dec 2026 · read-only · nothing deployed

| Pull request | Head reviewed |
| --- | --- |
| munaxa/munaxa-identity#64 | `5cc3786` (code in `1ce1611`) |
| munaxa/munaxa-work#97 | `c0ce4e0` |
| munaxa/munaxa-school#54 (new) | `9831bce` |

## Result

**Both Mediums are fixed. 0 Critical, 0 High, 0 Medium remain. 4 new Lows and 1 residual Low.** [V] = read in the code at these heads.

## The first review's findings

| Finding | Status | What was checked |
| --- | --- | --- |
| M-1 setup code survives promotion | **Fixed** [V] | `redeemSetupCode` calls the shared `privilegedAccount` check (admin grants, privileged roles, role lost in 30 days) after the code is spent. If the check is not wired, every code is refused. |
| M-2 lockout through sequential numbers | **Fixed** [V] | Work sends a number only for a login with no email, or when an administrator asks (`employee-logins.service.ts`). Identity counts failures per typed number and organisation. Past `min(5, LOGIN_MAX_ATTEMPTS-1)` failures it signs in as the unknown-number sentinel, so number guesses alone stop adding to the account's counter. Residual: see L-6. |
| L-1 reset handles `employee:<id>` | **Fixed** [V] | `request` (`processable`) and `redeemCode` refuse such identifiers. |
| L-2 dead `withdrawSetupCode` | **Fixed** [V] | Removed. M-1 now re-checks at redemption instead. |
| L-3 flash cookie not cleared | **Mostly fixed** [V] | Middleware drops the cookie on the next page that does not name it. A reload of the same result page within 60 s still shows the code. That is acceptable. |
| L-4 nobody told of code issue/use | **Accepted** | The person has no address. Every issue and redemption is audited. |
| L-5 privileged role on no-email login | **Fixed** [V] | `addWithoutEmail` refuses `mfaPolicy.isPrivilegedRole`. Setup codes are now limited to logins made by the same product (`madeBy`). |

## New in this round

Identity adds two calls: School's OIDC client can add a login with no email (`POST /api/auth/oidc/accounts` with `employeeNumber`, 200 per organisation per client per day). It can also ask for its setup code (`POST /api/auth/oidc/accounts/setup-code`). Both use the client secret only (server-to-server, edge-limited). The setup code is given only for an active login with no email that this client made, never a privileged one, and counts towards the organisation's 100 per day. The id token leaves out `email` and sets `email_verified: false` when the account has no address.

School (#54): `User.email` is nullable. A database check keeps a user with no email from having a School password or Firebase link. Access without email is given only to a school on Munaxa sign-in, with a valid employee number and no system administration, finance or HR role. Custom roles holding tenant, school, user or role manage are also refused. `setRoles` applies the same rule later. School stores Identity's `sub` at grant time and refuses a `sub` held by another user, deleted users included. An id token without `email` is matched by subject only, never by address. Setup codes need `user:manage`, are refused for self, disabled or suspended users and privileged roles, and are audited without the code. Docs and Work still require a verified email in the token, so they fail closed for these logins.

Checks that passed [V]: tenant scoping of every School lookup (`tenantId` in each `where`), the subject conflict check, `resetPassword` never emails a user with no email (and the database check refuses a School password for them), and the forgot-password path skips users with no email. The id token cannot be read as "no email" when an address is present but unverified, because `email_verified` must still be true.

### L-6 (Low, residual of M-2): the number cap can still add up to a lockout

The cap is `LOGIN_MAX_ATTEMPTS - 1` (at most 5), and its counter lives `LOGIN_LOCKOUT`. Platform's failure window is 15 minutes (`attemptWindow`). If `LOGIN_LOCKOUT` is set shorter than 15 minutes, a second round of number guesses fits inside one Platform window and locks the account. Even at defaults, one real typo by the person plus a number walk reaches the limit. **Fix:** use a cap of `floor(LOGIN_MAX_ATTEMPTS / 2)` and a counter lifetime of `max(LOGIN_LOCKOUT, 15 minutes)`.

### L-7 (Low): `madeBy` matches the OIDC client by prefix

`oidc-setup-code.service.ts` checks `createdBy.startsWith('oidc-client:' + clientId)`, so a client `school` would also match logins made by a client `school-mobile` or `school2`. The organisation API's prefix ends in `:`, so it is not affected. **Fix:** compare `createdBy === 'oidc-client:' + clientId` (the value `inviteWithoutEmail` writes).

### L-8 (Low): School asks for no fresh confirmation before a setup code

The organisation API (Work) needs a fresh reauthentication, spent by one request, and the second factor when the administrator has one. School's `POST /users/:id/setup-code` needs only a session with `user:manage`. Identity's client path trusts School's decision. A stolen School administrator session can therefore take over a driver's sign-in without re-entering a password. **Fix:** require a recent sign-in (or `acr: mfa` when the administrator has two-step) for this route, matching Work.

### L-9 (Low): a custom role edited after access is given can make a no-email user privileged

`setRoles` and the grant both check roles, but editing a custom role's permissions (`rbac.service.ts` role update) does not re-check users with no email who hold it. Identity's redemption check (M-1 fix) knows only Identity roles, not School's. The permission list `ADMINISTERS` also omits finance and HR permissions (`finance:manage`, `finance:approve`, `payroll:prepare`, `hr:*`), although the matching system roles are refused. An administrator could hand out a code, redeem it themselves, then give that driver's custom role `finance:approve`, which defeats the "no role that runs the school" rule. **Fix:** refuse a role-permission change that would give an administering, finance or HR permission to a role held by a user with no email, and extend `ADMINISTERS` with those permissions.

### L-10 (Low): the School setup-code audit names no actor at Identity

Identity's audit for the client path has no `actor` (only `via: oidc-client:school`). School's own audit names the administrator, so the trail is complete only across both systems. **Fix:** optionally pass School's user id as an opaque `requested_by` and record it.

## Not covered

No tests were run. The School mobile and admin UI changes were skimmed for secrets in storage or URLs only.

## Follow-up check (identity `b626071`, school `72ef88c`)

All five addendum Lows were fixed. I checked each in the code [V]:

- **L-6:** the cap is now `floor(LOGIN_MAX_ATTEMPTS / 2)` and the counter lives `max(LOGIN_LOCKOUT, 15 min)`.
- **L-7:** an exact `createdBy === 'oidc-client:<id>'` check (`madeByClient`).
- **L-8:** the administrator's `lastLoginAt` must be within 15 minutes. This checks the account, not the session, so it is weaker than Work's per-session confirmation (a stolen session passes if the real administrator signed in recently). Accepted as Low.
- **L-9:** `ADMINISTERS` now covers the finance, payroll and HR permissions. A role permission change is rolled back when a holder has no email and the role would become privileged. Tests were added.
- **L-10:** School sends an optional `requested_by`, and Identity records it in the audit event.

**Final: 0 Critical, 0 High, 0 Medium open.**
