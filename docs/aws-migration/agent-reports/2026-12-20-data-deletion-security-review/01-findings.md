# Round 1 findings

Reviewed heads: control#37 dd895d6, docs#211 5c9a94c, work#189 36dabf9, school#68 78f601f, identity#87 3a3f821, platform#527 4a69a1f.
Result: 0 Critical, 0 High, 4 Medium, 5 Low, 4 Info.

## Medium

**M-1 (identity#87) Identity closes an organisation on the product's client secret alone.**
Nothing proves that Control handed out a deletion. Work's and School's client secrets live in their internet-facing API tasks. One leaked secret could erase every organisation that client serves (accounts, passkeys, sessions, audit trail), and that can't be undone. control-approval.ts already protects grants for exactly this reason ("a fault in School would otherwise reach every customer's Docs and Work people").
Fix: Control signs a deletion approval for each item it hands out (for example typ `munaxa-organisation-deletion`; product, organisation key or id, jti = deletion id, short exp). The product passes it on, and Identity checks it with the same machinery as the grant approval: the product matches the client, the organisation matches, and the approval is used once.

**M-2 (work#189, school#68, platform#527) The delete-everything powers sit in the internet-facing API tasks.**
work-api gains s3:DeleteObject + s3:DeleteObjectVersion on every `tenants/*` key (before this change: Put/Get only). school-api gains s3:DeleteObjectVersion. work_app can call `app_close_tenant` + `app_purge_tenant` for any tenant id, and the database checks nothing except that one hour has passed since the close. A compromised API could therefore wipe every customer's files, version history included (S3 has no other backup), together with finalised payroll and audit rows.
Fix: run the Work and School deletion workers as their own single-copy tasks, each with its own task role and DB role, the way docs-cloud-setup already works. The API roles and work_app keep none of these rights.

**M-3 (control#37) A deletion goes ahead even when no reminder was sent.**
`CONTROL_EMAIL_TRANSPORT` defaults to `none`, and `control_email_config` defaults to null. A customer with no contact email, or a Resend failure, has the same effect. `pendingFor` hands the row out at `dueAt` either way.
Fix: hand a row out only once the 7-day reminder is recorded, or once an operator records "told another way". After a successful send, push `dueAt` to at least 7 days later.

**M-4 (control#37) Delete-now is one operator, takes effect in minutes, and can't be undone.**
It needs no second person, has no waiting period and sends the customer no notice. One operator (or a stolen operator session) can cancel a subscription and press delete-now, and any cloud customer's data is destroyed in minutes, S3 versions included.
Fix: delete-now sets `dueAt` to now + 24 to 72 hours, with an undo that restores the old date, and emails the customer contact at once. Optionally, ask a second operator to confirm.

## Low

- **L-1 (work#189)** `app_close_tenant`, `app_purge_tenant` and `app_purging` keep PostgreSQL's default EXECUTE for PUBLIC. The repo's own pattern (`app_set_up_cloud_tenant`) revokes from public and grants only to the role that needs it. Only work_app and NOLOGIN roles can connect, which is why this is Low.
- **L-2 (work#189, school#68)** Work and School delete any tenant id that Control names. Docs refuses tenants it did not make (catalogue tenants). Munaxa's own Testing or demo companies, if linked as cloud tenants, would be deleted 90 days after a mistaken cancel. Refuse tenants that the cloud setup did not create, or keep a protected list.
- **L-3 (identity#87)** "erased" and "closed" delete the organisation's audit trail, and the action itself is recorded only in the application log ("left" does get an audit event). Write a durable record outside the organisation: organisation id, client, deletion id, counts.
- **L-4 (identity#87)** An organisation the product "left" (one that existed before and was granted through an approval) is never erased when its last product leaves, so the customer's accounts stay with no end date. Report this to Control, or list it for an operator.
- **L-5 (school#68)** The school is not closed before the purge. Existing School sessions keep working until the row is gone, and an upload after the final erase leaves an orphan object under `tenants/<id>/`. Close or suspend the school first so its sessions are refused, then erase and purge.

## Info

- **I-1** The RDS final snapshot (`skip_final_snapshot = false`) is kept with no end date, while the terms say backups are gone within 35 days. Document this exception or set an end date.
- **I-2** The Work and School workers run in every API replica. Repeats are safe (locks and idempotent steps) but duplicate the calls. The M-2 fix removes this.
- **I-3** The sweep backfill orders by `cancelledAt desc`, which puts NULLs first. A cancelled subscription with no `cancelledAt` is never scheduled. This fails safe.
- **I-4** A School group (`Organization`) row, with its name and billing email, stays after its last school is deleted.
