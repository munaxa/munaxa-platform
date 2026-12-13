# Re-review: fixes and the new "end a leaver's sign-in" (13 Dec 2026)

Heads re-read: munaxa-identity#77 `bea6add` (fix commits `30344b5`, `07d5d1f`, `bea6add`) and munaxa-work#156 `1b301e2` (`4ccbf9e`, `1b301e2`). Owner picked "Yes" for M-2, so the builder added the block feature to the same PRs; it is reviewed here too.

## Status of the first-pass findings

| Finding | Status | Evidence |
| --- | --- | --- |
| M-1 reset ends sessions only at home | **Fixed** [V] | `PasswordRecovery.complete` now calls `#revokeMemberships` after the home unit of work, same pattern as `PasswordChange`; `complete` only runs for the account that holds the password (`passwordHash !== null`), so `memberships()` is asked of the home as `CredentialHomes` requires. Every reset path (link, typed code) ends in `complete`. Integration test added. A failed membership revoke is logged, not retried (same as password change). |
| M-2 no org-side way to end a used login | **Fixed** (owner said yes) [V] | New `POST/DELETE …/accounts/:accountId/sign-in-block` (Identity) and `POST/DELETE /api/v1/identity/members/:membershipId/sign-in-block` (Work, `identity.employee-login.manage`, second factor). See below. |
| L-1 offline / no-access-token Sign out | **Fixed** [V] | Identity `logout` with only a refresh token and `organization` rotates it once to find its session, then `revokeSession` (all bound tokens). A used token is a replay and ends the lineage. The app stores the unconfirmed sign-out in secure storage and retries at launch until Identity answers 200. |
| L-2 iPhone reinstall wipe local only | **Fixed** [V] | `forgetEarlierInstall` reads the earlier session before `deleteAll()` and sends the same revoke, not awaited. |
| L-3 fingerprint lock is a screen | Open, optional (builder left it) | Unchanged. |

## The new sign-in block: what holds [V]

- Caller: `employeeLoginOfficer` (product administrator, or HR with the employee-login grant), grants read fresh, and a second factor or a recent re-confirmation.
- Target: an account of the caller's own tenant, made by this product (`createdBy organisation-api:<product>:`); never the caller's own; never a privileged or recently privileged account; HR only for logins that hold just the employee role (`withinScope … holdsEmployeeRole`).
- Effect: `lockdown.disable` (status, token version, every session and refresh token, audited) plus outstanding reset links and setup codes revoked. A linked membership (ADR-0010) is disabled in this organisation only.
- Work adds only the tenant: the membership is looked up in the caller's tenant and Identity decides again.

## New findings

### L-4 Low: an organisation can lift a block that Munaxa staff or an automatic lockdown later put on the same account [V]

Unblock is allowed when `updatedBy` starts with `organisation-block:`. `UserDirectory.setStatus` (used by `lockdown.disable`, which the operator CLI and automatic lockdowns call) changes `status` and `disabledAt` but not `updatedBy`, and the operator `disable` does not refuse an account that is already disabled. So if HR blocks a leaver and Munaxa staff then disable the same account (for example after a compromise), the marker is still the organisation's and HR's unblock re-activates it.

[R] Have every non-organisation disable overwrite `updatedBy` (for example `operator:<reference>` / `system:lockdown`), or let unblock check that the latest `auth.account.locked` audit event was the organisation's.

### L-5 Low (residual): a home credential another organisation also uses cannot be blocked [V]

Correctly refused (`ACCOUNT_ELSEWHERE`), because disabling it would lock the person out of the other employer. But this organisation is then left with no way to end that person's sessions here. Rare today (a person with one account in two companies).

[R] For that case, end the sessions in this organisation only (`revokeAllForUser` on this tenant) and remove its roles, without disabling the credential.

### Info

- I-7 A sign-out that is reinstalled before it reaches Identity is lost: the pending sign-out lives in the same Keychain that the fresh-install wipe deletes, and `forgetEarlierInstall` reads only the session, not the pending entry. Harmless: nothing on the phone holds the token any more.
- I-8 The phone treats any 200 from `/native/revoke` as done; Identity answers 200 even when its own revoke failed internally (RFC 7009 style). Acceptable.
- I-9 A Work admin or Work HR can lift any block another Work admin made (both pass `check()` for that product). Matches the "HR manages employee-only logins" rule.

## Result after re-review

**0 Critical, 0 High, 0 Medium open.** Open: L-3 (optional), L-4, L-5 and Info. CI on both new heads was still running when this was written; the reviewer did not merge either PR.
