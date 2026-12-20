# Re-check of the fixes

Heads: control 48f084e, docs 7ec0e4c, work 8b02c26, school 8c91aeb, identity f2dbc97, platform 0a16fa5. Each fix was read in the diff.

| Finding | Fix | Status |
| --- | --- | --- |
| M-1 Identity close trusted the client secret alone | Control signs a `munaxa-organisation-deletion` JWS with its licence key for each item it hands out: org from the finished onboarding, product, jti = deletion id, valid 1 hour. Identity checks it with `ControlApprovals` (typ, iss, aud, org = the organisation's key, product = the client's product, jti = deletion) and otherwise answers 403 `approval_refused`. A grant approval and a deletion approval can't stand in for each other (different typ). Apps without an approval skip Identity and report `none`. | Fixed [V] |
| M-2 Erase powers in the internet-facing APIs | Work: its own `dist/cloud-deletion.js` (`WORK_CLOUD_DELETION`), with a one-copy `work-cloud-deletion` ECS task that runs as the owner DB role and is the only role with S3 DeleteObject/DeleteObjectVersion/ListBucketVersions on `tenants/*`. work-api is back to Put/Get. School: its own `dist/deletion.js` (`SCHOOL_DELETION`). school-api has lost DeleteObjectVersion and ListBucketVersions. Both workers were removed from the API modules. | Fixed [V] |
| M-3 Deletion without a reminder | `pendingFor` hands out only rows with `reminded7At` or `toldAt` set. Overdue rows are reminded first. A successful 7-day reminder moves `dueAt` to at least 7 days later. An operator "Told another way" (`/told`, records how and who) also waits 7 days. | Fixed [V] |
| M-4 Delete-now immediate | Delete-now now sets `dueAt` to now + 48 hours, keeps `previousDueAt`, emails the customer at once, and offers `undo-delete-now` until hand-out. It is refused if the deletion is already within 48 hours. | Fixed [V] (a second operator was not added; optional) |
| L-1 PUBLIC execute | `app_close_tenant`/`app_purge_tenant` are revoked from PUBLIC and work_app in the migration and again after `GRANT EXECUTE ON ALL FUNCTIONS` in runtime-grants.sql. | Fixed [V] |
| L-2 Non-cloud tenants | Work: `app_close_tenant` and the worker refuse a binding whose `created_by` is not `cloud-setup:` (`not_a_cloud_tenant`). School: refuses a school without `identityOrganisation`. | Fixed [V] |
| L-3 No durable record of an Identity erase | New `identity_organisation_closure` table (forced RLS, no runtime grant), written only by definer `identity_record_closure` for left, erased and closed. | Fixed [V] |
| L-4 Left organisations linger | Apps report what Identity did (`erased/closed/left/gone/none/not-ours`). Control stores it as `organisation_result` and shows it to operators. | Fixed (visible to operators; erasing a left organisation stays a manual decision) [V] |
| L-5 School not closed first | The school is set SUSPENDED and its refresh tokens deleted before anything is erased. | Fixed [V] (access tokens already issued live only until they expire) |
| I-1 RDS final snapshot | Documented here: the final snapshot taken if the database instance is ever destroyed has no end date and holds every customer's data. Delete it by hand within 35 days if that ever happens. | Documented |
| I-2 Workers in every replica | Removed by M-2 (one copy). | Fixed |
| I-3 NULL cancelledAt first | `nulls: 'last'`. | Fixed |
| I-4 School group left | An empty `Organization` row is deleted with its last school. | Fixed |

## Notes [V]

- School has no deletion task in AWS yet, and school-api no longer has the version rights. Cloud School deletions can't run in AWS until a School deletion task is added (nothing is deleted wrongly in the meantime).
- Control signs one approval per pending item on each pass (a KMS Sign call each time). This is fine at current volumes.
- CI: the red jobs at those heads (prettier, and the 400-line budget) were fixed in identity d2be668 (ADR formatting) and work 26bbd2f (spec formatting; the S3 eraser moved unchanged into `cloud-deletion.eraser.ts` with the same `tenants/<uuid>/` guard, so the worker is 385 lines). I read both: no change to behaviour.
