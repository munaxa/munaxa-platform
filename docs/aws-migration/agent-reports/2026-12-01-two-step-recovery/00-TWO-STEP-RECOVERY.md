# Lost two-step device: administrator reset and "Recovery codes" page

**Date:** 1 Dec 2026. **Owner request:** Tamer, 11:21 UTC: "if someone lost his mfa how he can
retrieve or reset it?" and 11:26 UTC: "Yes, build both" (an organisation administrator resetting a
staff member's two-step sign-in, and a page to get new recovery codes).

**Status:** munaxa-identity#56 MERGED (`24f8650`), munaxa-work#89 MERGED (`e777115`). **Nothing
deployed**: the new Identity and Work images reach Testing at the next Testing apply, which needs the
owner's yes.

## What a person who lost their phone can do now

In order of preference ([V] Identity `docs/runbooks/mfa.md`, "Lost device"):

1. **Use a recovery code.** Each person has 10. The new **Recovery codes** page
   (`/api/auth/mfa/recovery-codes`) shows how many are left and makes a new set after the person
   confirms with their password and an authenticator code (or a recovery code). The new codes are
   shown once. People who sign in only with Microsoft or Google sign in again first. The page is
   linked from Identity's signed-in page, from the Work admin header and from the Work employee
   portal header, and takes each product's colours.
2. **Ask their organisation's administrator** to reset it (Munaxa Work: **Access**, the member,
   **Reset two-step**). The person is signed out everywhere, emailed, and sets two-step up again at
   the next sign-in. Their password is not touched.
3. **Munaxa staff** (`operator-cli mfa-reset`) for everything an administrator may not do.

## Administrator reset: the rules Identity enforces [V]

`POST /api/auth/organisation/products/:product/accounts/:accountId/two-step-reset` (Identity
`docs/runbooks/organisation-roles.md`, "Two-step reset"). Work calls it as
`POST /api/v1/identity/members/:membershipId/two-step-reset` for its own tenant's member only.

- **Who:** the product's administration grant, a session that passed two-step, the product
  credential, and **a fresh confirmation** (sign-in or re-confirmation within 5 minutes). One
  confirmation authorises one request, claimed under the organisation lock, so it cannot be raced.
- **Whom:** only an active account of the administrator's own organisation that has two-step;
  never themselves (`SELF_RESET`); never a person who also belongs to another organisation
  (`ACCOUNT_ELSEWHERE`, Munaxa resets those).
- **Administrators, privileged roles, and anyone who lost a role in the last 30 days need two
  administrators:** the first request answers "waiting for a second administrator" and emails the
  person; a different administrator must ask too within 24 hours. Both must have administered for
  at least 7 days and neither may have been appointed by the other, directly or through others
  (`SECOND_ADMINISTRATOR_REQUIRED`). So one administrator, or one stolen administrator session,
  cannot strip another administrator's two-step.
- **What happens,** in one transaction under the organisation's lock: token version bumped, every
  session ended, the factor and all recovery codes removed, chained audit record
  (`auth.mfa.removed`, reason `organisation-admin-recovery`, naming both administrators). Then the
  person is emailed in their language with a link to change their password if they did not ask.
- **Limits:** 20 resets per organisation per day; refused if no email can be sent.

## Security review [V]

Independent review of identity#56 and work#89 before merge: **0 Critical, 1 High, 2 Medium, 5 Low**.
All fixed except L2 (accepted: `ACCOUNT_ELSEWHERE` tells an administrator what the Work screen
already shows). Two follow-up re-reviews of the fixes:

| Finding                                                                  | Fix                                                                                     |
| ------------------------------------------------------------------------ | --------------------------------------------------------------------------------------- |
| H1: demote-then-reset, or an alias administrator, beat the two-admin rule | 30-day demotion memory; both administrators 7 days old and not appointed by each other (whole chain traced, at most 64 lookups) |
| M1: one confirmation could authorise several resets                      | Confirmation claimed once, under the lock                                               |
| M2: waiting request stored inside the transaction                         | Stored after the audit record commits                                                   |
| L1, L3, L4, L5                                                           | Memberships elsewhere in any state refuse; daily count given back on rollback; email on a first request; recovery-codes form spends its confirmation if it fails |
| Re-review N4 (Low): counter give-back across midnight                     | Same day key used                                                                       |

Remaining accepted Lows: a role that only inherits the administration grant does not count as an
approver (a refusal, never a bypass); organisations whose administrators are all newer than 7 days,
or whose appointer left, go to Munaxa staff.

## Evidence

- identity#56 CI `verify` (whole app over HTTP with Postgres and Redis, including the new
  `two-step-recovery.http.integration.test.ts`: reset, refusals, two-admin flow, demotion, alias in
  both orders, appointment chains, single-use confirmation race, recovery-codes page and CSRF) and
  images: success on `686e9ab`. Merged `24f8650`.
- work#89 CI (lint, typecheck, unit tests including `employee-logins.two-step.spec.ts` and `login-actions.test.ts`, build, images, standards, product isolation): success on `5c3813c`. Merged `e777115`.
- Screens: [Work colours, English](screens/codes-work-en.png),
  [School colours, Arabic](screens/codes-school-ar.png), [new codes shown once](screens/codes-new-work.png).
  "Munaxa" stays in Latin letters in Arabic pages and emails.

## Next

- [O] Say yes to the next Testing apply to see it in Testing (Identity and Work images from main).
- School and Docs administrators can be added later; Identity only knows Work's administration
  grant today.
