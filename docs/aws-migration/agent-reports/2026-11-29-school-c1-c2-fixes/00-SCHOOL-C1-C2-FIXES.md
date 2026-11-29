# School C-1 and C-2 fixed: logins connected to records, staff invited through Munaxa (29 Nov 2026)

**Status: DONE in repo.** Nothing is deployed, nothing is applied, and AWS was not touched. Testing stays off until the owner says so.

The owner said "Yes" at 17:50 UTC to fixing the two Critical gaps from the new-customer walkthrough (`2026-11-29-school-new-customer-walkthrough/`). An independent security review found no Critical or High issues (munaxa-platform#228, `2026-11-29-school-account-linking-review/`). Its Medium and Low follow-ups are fixed too, and its fix confirmation (`01-FIX-CONFIRMATION.md`) found M-1, L-1 to L-4, I-1 and I-2 fixed and one new Low, L-5, which identity#40 fixes.

## What changed

| PR | Merged | What |
|---|---|---|
| munaxa-identity#38 | `8f9746c` | `POST /api/auth/oidc/accounts`: a product invites a member of its own organisation to Munaxa sign-in (client credentials, organisation taken from configuration only). New local account: random unusable password plus an emailed link to choose one, which also checks the address. Company-domain address: a password-less account bound at the first company sign-in. An existing account is reported and never changed. Off unless `IDENTITY_OIDC_ACCOUNT_INVITES=enabled`, which also needs the provider and password reset. |
| munaxa-identity#39 | `f51a186` | Review M-1, L-1, L-2, I-1, I-2. Only clients named in `IDENTITY_OIDC_INVITE_CLIENTS` may invite. Startup refuses a named client that shares its organisation with another client. One invitation per address per organisation per 10 minutes (429). Re-invites only accounts an invitation made and nobody has used. No `sub` on `exists`/`disabled`. Concurrent creates give 409 instead of 500. |
| munaxa-identity#40 | `04d429f` | Review L-5 (from the fix confirmation): the shared-organisation startup check now ignores letter case, as the organisation lookup does. |
| munaxa-school#36 | `730b4f2` | **C-1:** "Give app access" on a parent, student or employee finds or creates the School account and connects it to the record (`userId`), and for teachers the teacher record too. Parents and students get a temporary School password. **C-2:** staff of a school that signs in with Munaxa get no School password: School asks Identity to invite them (status `INVITED`), shows the result, and can re-send. A leftover temporary School password is discarded at the first Munaxa sign-in, so staff are no longer sent to the change-password page. |
| munaxa-school#37 | `b2da532` | Review L-3 and L-4. "New user" connects a record only when the admin ticks it (record emails are set by the registrar and HR). Forgot password sends no School password to staff who sign in with Munaxa. Clear messages for Identity's 429 and 409. |

## Evidence

- Identity: integration tests `oidc-accounts.integration.test.ts` 11 pass, config tests 96 pass, CI green on both PRs.
- School: `app-access.e2e-spec.ts` 10 pass, `identity-sign-in.e2e-spec.ts` passes, auth/users unit tests 63 pass, API and admin typecheck and lint clean, CI green on #36 and #37.
- Local walkthrough re-run with School, Identity and the School portal from the branches:
  - The principal gave access to parent Omar (connected to his existing account) and parent Huda (temporary password; she sees her child), and to teacher Sara. Sara's teacher schedule and HR self-service both answer 200.
  - The principal created receptionist Rami. The invitation email arrived, Rami chose a password through the link, signed in to School with Munaxa and landed on the dashboard, with no change-password page.

## Before turning invitations on in Testing (each needs the owner's yes)

1. Give the demo school its own Identity organisation. Today `school-munaxa-demo` shares `munaxa-group` with Docs, and Identity now refuses to start with invitations on in that state (M-1).
2. Set `IDENTITY_OIDC_ACCOUNT_INVITES=enabled` and `IDENTITY_OIDC_INVITE_CLIENTS=<the School client>` in the Testing Identity configuration, with email delivery working (`identity_email_config`).
3. Publish and pin the new Identity and School images.

Until then, School behaves as before for staff of a school without Munaxa invitations: the admin sees "unavailable" and an operator creates the Munaxa account.

## Still open from the walkthrough

7 High, 15 Medium and 10 Low findings remain as listed in the walkthrough report (guided school setup, the two-step verification dead end, Arabic layout, teacher app scope, and others). None is part of this change.
