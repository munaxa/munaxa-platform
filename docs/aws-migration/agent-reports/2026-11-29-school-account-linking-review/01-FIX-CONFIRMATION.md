# Addendum: confirmation read of the fixes (29 Nov 2026)

Follow-up to `00-SCHOOL-ACCOUNT-LINKING-REVIEW.md`. Read-only, code only. I read the changes since the
reviewed heads: munaxa-identity `8f9746c..f51a186` (identity#39, already merged) and
munaxa-school#37 at head `1be5353`, compared with the reviewed school#36 head `4302e78` (#37 carries
all of #36 plus the fixes; #36 is not merged).

## Verdict

**Every finding is fixed except one new Low (L-5).** L-5 is a gap in the M-1 fix that only a mistake
in operator configuration can open. There are still no Critical or High findings, so school#37 is
fine to merge.

| Id | Status | Evidence |
| --- | --- | --- |
| M-1 | **Fixed** (see L-5) | `IDENTITY_OIDC_INVITE_CLIENTS` names the clients that may invite (403 `invitations_not_allowed` for others). Startup refuses invitations when the list is empty or names a client that is not configured, and refuses a listed client that shares its organisation with any other configured client (`oidcProviderIssues`, with tests). The Testing binding (`school-munaxa-demo` and `docs-munaxa-group` both on `munaxa-group`) can therefore no longer start with invitations on. |
| L-1 | **Fixed** | Re-invite only when `createdBy` starts with `oidc-client:`, the address is unchecked, there is a password hash, and no password was set after creation (`passwordUpdatedAt` within 60 s of `createdAt`). Operator-made or in-use accounts answer `exists`. |
| L-2 | **Fixed** | One invitation per organisation + address per 10 minutes (`cache.setIfAbsent`, keyed on a SHA-256 of tenant id and address, counted before any lookup; 429 `invited_recently`). School shows this as `recently`. The edge budget is still the shared `sso-per-ip` rule, but with one invitation per address the remaining exposure is the per-address count of distinct addresses, which is acceptable. |
| L-3 | **Fixed** | School `requestPasswordReset` now does nothing (same silent 202, audit `reset.skipped_munaxa`) for an account that `signInWithoutMunaxa` would refuse. In `emergency` mode school administrators still get one, which is the intended break-glass path. |
| L-4 | **Fixed** | Creating a user no longer links anything on its own. `POST /users/link-candidates` (`user:manage`) shows the matching parent or employee record by name. `create` links only records listed in `linkRecords` (at most 2, `parent:`/`employee:` + UUID) that are still candidates, checked again inside the same transaction. |
| I-1 | **Fixed** | `sub` is returned only for an account this request created or re-invited. |
| I-2 | **Fixed** | Both create paths go through `createOnce` (unique violation gives 409 `try_again`; School maps it to `unavailable`, worth retrying). |

## L-5 Low (new): the shared-organisation check is case-sensitive, the organisation lookup is not

**Where:** munaxa-identity `packages/config/src/oidc-provider.ts` (`other.organisation ===
client.organisation`; `ORGANISATION` allows upper case) and `apps/api/src/persistence/tenant-directory.ts`
(`idForKey` lower-cases the key).

`IDENTITY_OIDC_CLIENTS` entries `school-x|Acme|...` and `docs-x|acme|...` count as two organisations
for the startup check, but both resolve to the same Identity organisation. That reopens M-1 for
that configuration. Only an operator writing the client list can cause this, and it is a typo
rather than an attack, so the rating is Low.

**Fix:** compare `organisation.trim().toLowerCase()` in `oidcProviderIssues` (or refuse an
organisation key with upper case in `parseOidcClients`), and add a test with mixed case.

## Rollout notes (unchanged by the fixes)

- Testing cannot turn invitations on while the demo school shares `munaxa-group` with Docs.
  Startup now refuses it. The school needs its own organisation first.
- An invitation that failed to send (`invitation_not_sent`) also uses up the 10-minute window, so
  the administrator has to wait before resending. That is a usability point only.
