# Security review: deleting a cancelled customer's data after 90 days

Date: 20 Dec 2026. Reviewer: independent Claude thread "Review data deletion after cancelling security". This review only read the code: it merged no code PR and deployed nothing.

## Scope

This review covers the build Tamer approved on 20 Dec (report [2026-12-20-data-after-cancelling](../2026-12-20-data-after-cancelling/)). The rule: after a cloud subscription is cancelled, the customer gets 90 days of export-only access, receives reminders 30 and 7 days before, and then each app deletes its data. All PRs are on branch `claude/project-thread-vsncb5`.

| PR | First reviewed | Re-checked |
| --- | --- | --- |
| munaxa-control#37 (90-day clock, reminders, hold, delete-now) | dd895d6 | 48f084e |
| munaxa-docs#211 (drop the customer database, erase every S3 version) | 5c9a94c | 7ec0e4c |
| munaxa-work#189 (SECURITY DEFINER close and purge, immutability triggers stand aside only inside the purge) | 36dabf9 | 8b02c26 |
| munaxa-school#68 (purge the school and its files) | 78f601f | 8c91aeb |
| munaxa-identity#87 (`organisations/close`, `identity_close_organisation`) | 3a3f821 | f2dbc97 |
| munaxa-platform#527 (S3 version rights, Control email setting) | 4a69a1f | 0a16fa5 |

## Result

- **Round 1: 0 Critical, 0 High, 4 Medium, 5 Low, 4 Info.** Details are in [01-findings.md](01-findings.md).
- **Re-check: every finding is fixed or documented, so 0 are open** ([02-recheck.md](02-recheck.md)).
- Security is unaffected, but when this report was written 3 CI jobs were red on formatting and file size (identity "verify" prettier; work prettier plus the 400-line budget). The builder thread is fixing them.

## What held up from the start [V]

- **Customers' data stays separate.**
  - Control hands a deletion only to the deployment that holds the tenant (`deploymentId` + product). `tenantRef` is unique per product.
  - Docs erases `<prefix>/` with a trailing slash, and the prefix must pass `isErasablePrefix`. It refuses catalogue tenants and databases it did not claim.
  - Work deletes `where tenant_id = $1` under forced row-level security, with the tenant set for the transaction only. The immutability triggers stand aside only when the tenant's closure row holds the current transaction id, and the runtime role cannot write that row.
  - School deletes only rows with the school's id plus its own cascade.
- **Left versus erased in Identity follows ADR-0010 and ADR-0011.**
  - Only the single client that serves an organisation can close it (unique index on `identity_oidc_client_organisation.tenant_id`). Munaxa's own keys are reserved.
  - An organisation the app was only approved into, or one a configured client still names, is **left**.
  - People whose password "home" is there but who belong to another organisation keep that home account, and the organisation becomes **closed** (key and name replaced).
- **Nothing is deleted for a customer that isn't cancelled.**
  - CANCELLED is terminal in the lifecycle, so it cannot be reactivated.
  - A new sale stops a scheduled deletion and refuses a tenant whose deletion has started.
  - Hand-out locks the tenant and re-checks that there is no live subscription, that the deletion is not on hold, and that the version still matches.
  - Own-server tenants are never scheduled.
- **Retries:** every step is idempotent, and a tenant that is already gone counts as done. Failures are reported to Control once, and Control hands the deletion out again.
- **Backups:** RDS automated backups expire after 35 days, as the terms say. S3 has no other copy of a file once its versions are erased.
