# 01 Re-review of the fixes (18 Dec 2026)

Builder heads re-read: munaxa-docs#203 `657e246`, munaxa-work#187 `27d899d`, munaxa-identity#85
`5b77e52`. Read-only; tests not re-run (the builder reports them green).

**Result: 0 Critical, 0 High, 0 Medium open. 1 Low partly open (L-1), 2 new Info.**

| Finding | Status | What changed |
| --- | --- | --- |
| M-1 Docs: an existing database could be reused | **Fixed** | See the note below the table. |
| M-2 Work: an existing Work user could not own a new company | **Fixed** | See the note below the table. |
| L-1 Work: `work_app` can call the binding function with any issuer | **Partly fixed** | The issuer must now be `https://`. The builder notes that a binding with a foreign issuer is inert, because Work trusts only its own `PLATFORM_AUTH_ISSUER`. The worker's own database role is deferred to the Terraform step. It stays a Low until then. |
| L-2 Docs: the `org` check could be skipped | **Fixed** | See the note below the table. |
| L-3 Docs: closing a customer was not immediate | **Fixed** | The last good directory answer is kept for 5 minutes at most, then only the catalogue is served. The ADR wording was corrected. |
| L-4 Docs: one bad directory row stopped every cloud customer | **Fixed** | Rows are placed one at a time. Only a row that cannot be placed is left out, and it is logged. |
| L-5 Identity: a refused Work owner still changed the organisation | **Fixed** | The administrator check runs before any role or account is written, and again after. A 60-second lock per organisation, kept in the cache, answers a concurrent call with `503 try_again`. Work retries that answer. |
| L-6 Docs: the setup task holds the owner credential | **Accepted for now** | Egress limits are written into ADR-0027 for the security groups, to be applied in Terraform. |

**M-1 (Docs).**

- `cloud-setup.ts:135-157` reserves:
  - the catalogue's short names;
  - any short name whose database would be `postgres`, `template0`, `template1`, the directory
    database, or a catalogue tenant's database.
- The check runs before any call to Identity (`docs-cloud-setup.ts:238`).
- A database is created only after the row records `database_claimed`.
- A database that exists without that claim is refused with `DATABASE_EXISTS`
  (`docs-cloud-setup.ts:259-267`).
- Because the database is now always this row's own, "already provisioned" can only mean this
  tenant.

**M-2 (Work).** `app_set_up_cloud_tenant` reuses the person's active workforce user, found through
`app_memberships_of`, and adds only the new membership. A user with no active membership, or an
inactive one, still answers `person_exists` (see I-B).

**L-2 (Docs).** The organisation is stored with the pending sign-in. `complete()` refuses a sign-in
through the cloud client when:

- the pending sign-in has no organisation;
- the tenant's organisation has changed since; or
- the token's `org` differs.

So the check now fails closed.

## New Info

- **I-A (Docs):** `01-directory.sql` adds `database_claimed` only inside `CREATE TABLE IF NOT
  EXISTS`. A directory database created before this change would never get the column, and the
  task would then fail on its first read. No such database exists outside local checks yet. Adding
  `ALTER TABLE docs_cloud_tenant ADD COLUMN IF NOT EXISTS database_claimed boolean NOT NULL DEFAULT
  false;` would make the file safe to re-apply.
- **I-B (Work):** a person whose workforce user is active but who has no active membership left
  (for example, removed from their only company) still gets `PERSON_EXISTS`. This is functional
  only; there is no security effect.

## Verdict

No open Critical, High or Medium. From a security point of view the PRs are fit to merge. Before
any production use, the remaining Low (L-1, the worker's own database role) and the L-6 egress
limits belong in the Terraform PR.
