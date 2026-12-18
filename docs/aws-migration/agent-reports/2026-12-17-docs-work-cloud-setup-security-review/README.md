# Security review: Docs and Work make a new cloud customer by themselves (17-18 Dec 2026)

Independent, read-only review. No PR was changed. Thread "Review Docs and Work cloud setup security",
started for the builder thread "Improve the Control website". Builder's report:
[2026-12-17-docs-work-cloud-setup](../2026-12-17-docs-work-cloud-setup/).

**Result: 0 Critical, 0 High, 2 Medium, 6 Low, 5 Info.** The core isolation holds: Identity serves
the Work and Docs cloud clients only organisations they made or Control approved; Work never gives
`work_app` write rights on bindings; Docs checks the ID token's `org` claim for directory tenants
and the API reads the directory read only. The two Mediums are about a new customer whose short
name or database collides with something that already exists, and a Work owner who already uses
Work elsewhere. Both are fixable in the open PRs before merge.

## What was reviewed (heads at review time)

| Repo | PR | Head |
| --- | --- | --- |
| munaxa-identity | [#85](https://github.com/munaxa/munaxa-identity/pull/85) | `71c3837` |
| munaxa-work | [#187](https://github.com/munaxa/munaxa-work/pull/187) | `28b559d` |
| munaxa-docs | [#203](https://github.com/munaxa/munaxa-docs/pull/203) | `569ef85` |
| munaxa-control | [#31](https://github.com/munaxa/munaxa-control/pull/31) | `aad4e91` (commit `03d95db` and `onboarding.service.ts`) |

Method: line-by-line reading of every changed file that runs in production, plus the code it calls
(Identity `organisationFor`, `identity_create_organisation` callers, Docs `ensureMunaxa` binding,
password sign-in with no password hash, `migrate-tenants.mjs`, post-migration grants; Control
onboarding scoping). Tests were not re-run (the builder's results are in their report).

## Findings

### M-1 Medium: a Docs customer can be given a database that already exists (Docs)

- `apps/api/src/cloud-setup/cloud-setup.adapters.ts:166-194` (`claim`) checks only the directory
  for a taken short name, never the catalogue.
- `cloud-setup.adapters.ts:246-258` (`ensure`) reuses any database that already has the name,
  instead of refusing it.
- `apps/api/src/cloud-setup.ts:84-89` and `docs-cloud-setup.ts:258` treat provisioning that answers
  "already exists" as success.

What happens:

1. **Short name of a catalogue customer** (for example a Testing or launch customer in
   `TENANT_CATALOGUE`). The row is written, the existing customer's database is "ensured" and
   migrated by the long-running task, provisioning answers "already exists", the row turns ACTIVE,
   and Control is told `done` with a tenant id that is never served (the registry ignores rows
   whose short name the catalogue owns). The new customer gets an invitation and a plan for a Docs
   space that does not open. No data crosses between customers (the other customer keeps its own
   sign-in), but billing and the operator are told something false.
2. **Short name `directory`** with the documented templates (`docs_{slug}` and directory
   database `docs_directory`, `.env.example`). `ensure` finds the directory database and runs the
   tenant migration in it. Prisma should stop on the non-empty schema, so this most likely ends as
   `MIGRATION_FAILED`, but the per-database SQL has already run there. If it ever completed,
   `post-migrate/01-tenant-isolation.sql:48` would give `edms_app` INSERT/UPDATE/DELETE on
   `docs_cloud_tenant`, which would let the API role rewrite which organisation may sign in to
   each customer.

Fix:

- `claim` refuses a short name or id the catalogue names (`SLUG_TAKEN`).
- Reserve `directory`, `postgres`, `template0`, `template1` and any short name whose database name
  equals the directory database's name.
- `ensure` creates the database and records that in the directory row (for example a
  `database_created_at` column, or `COMMENT ON DATABASE` with the row id). It refuses an existing
  database it did not create for this row.
- "Already provisioned" counts as success only when the provisioned tenant's id is the row's id.

### M-2 Medium: a Work owner who already uses Work elsewhere can never get a new company, and Identity is changed first (Work)

`app_set_up_cloud_tenant` (migration `20261218100000`, lines 89-97) refuses any person who already
has a `workforce_user` in any Work tenant (`person_exists`). The worker calls it only after Identity
has already:

- created the organisation;
- given `work-org-admin`;
- sent the invitation email

(`cloud-setup.worker.ts:131-138`).

So for anyone who already uses Work (one account per person, ADR-0010: the owner, an accountant
serving two companies, a group's HR lead):

- the request fails as `PERSON_EXISTS`;
- an administrator grant and an invitation remain for a Work company that does not exist;
- Control's operator learns that the address already uses Work at another customer.

This is a partial-state and information issue, not a cross-tenant one. It is Medium because it
breaks the "one account, many organisations" rule the owner set on 30 Nov for exactly this case.

Fix:

- Let the function reuse the person's existing `workforce_user` and add only the new tenant's
  membership. Membership is per tenant, and the user row is global by design.
- Or, at least, check `person_exists` in the database before any Identity call.

### L-1 Low: Work's runtime role can now write bindings through the function (Work)

- Migration lines 115-120 grant EXECUTE on the `SECURITY DEFINER` function to `work_app`, the
  internet-facing API's role.
- The worker runs inside every API replica, on the API pool (`cloud-setup.worker.ts:73-77`).
- The function takes any issuer (`p_platform_issuer`), not the configured one.

Code that can run SQL as `work_app` could bind (squat) any organisation not yet bound to Work. It
would make the real setup answer `taken`. It gives no rights, because roles come from Identity
tokens.

Fix:

- Pin the issuer inside the function (a setting written by the migration, or a one-row config
  table).
- Better, run the worker with its own database role (`work_cloud_setup`, EXECUTE only), so
  `work_app` keeps "may not write bindings" with no exception.

### L-2 Low: Docs `org` check can be skipped by a mid-request directory change (Docs)

`federation.service.ts:383` picks the cloud client through `cloudOrganisationOf`. Line 471 asks
`cloudOrganisationOf` again, and skips the check when the answer is now null. That can happen if the
30-second snapshot refreshes between the two calls and the row is gone or CLOSED.

The window is tiny, and the tenant is probably no longer served, but the check should fail closed.

Fix: carry the organisation inside the provider chosen at line 383, and refuse when the provider is
the cloud client and no organisation is known.

### L-3 Low: closing a Docs customer is not "at once" (Docs)

`directory-tenant.registry.ts:100-118`:

- a CLOSED row keeps being served for up to 30 seconds;
- during a directory outage the last good snapshot is renewed indefinitely, so a closed customer
  stays served until the directory can be read again.

ADR-0027 says closing "stops being served at once".

Fix: correct the ADR. Optionally, stop renewing a snapshot older than a few minutes for directory
tenants, while catalogue tenants stay served.

### L-4 Low: one bad directory row stops every cloud customer (Docs)

`directory-tenant.registry.ts:134-141`: if any row cannot be placed, none of the directory is
served. Every cloud customer is locked out by one row.

Fix: drop only the offending rows, and log them.

### L-5 Low: a refused Work owner still changes the organisation (Identity)

`work-owner.ts:122-135`:

- the Work system roles are re-saved (`defineRole` overwrites);
- the owner account is created in the organisation;

and only then is `refuseOtherAdministrators` checked. An `administrator_exists` refusal therefore
leaves a new password-less account in a live customer's organisation. This was already true of the
operator command, and is now reachable automatically. Two concurrent calls with different
addresses can also both pass the check (time of check vs time of use).

Fix:

- Check for other administrators first: look up the existing account by address to exclude it.
- Take an advisory lock per organisation around the check and the role grant.

### L-6 Low: the long-running Docs setup task holds the owner credential (Docs)

`edms_owner` owns every customer database. It now also has CREATEDB, and sits in an always-on task
that reads Control input and calls Identity. Until now it was used only by one-shot migration tasks.

The design keeps it out of the API (good). Its scope is still the whole cluster.

Fix (Testing is fine as is): give the task only Control and Identity egress plus RDS. Consider
having it start a one-shot migration task instead of holding the owner URL itself.

### Info

- **I-1 (Control):** `onboarding.service.ts` `after` is properly bounded: same customer, same
  organisation, other product, not FAILED, joining only. If the first request fails later, the
  joining one stays PENDING for ever. Show it to the operator.
- **I-2 (Work):** the worker runs in every API replica. `tries` and `running` are per process, so
  two replicas can work on one request at once. The advisory lock in the function and the Identity
  invitation dedupe make this safe, but logs will show doubles.
- **I-3 (Identity):** `work-owner` correctly requires a `work-` client in
  `IDENTITY_OIDC_ORGANISATION_CLIENTS` serving `*`, and an organisation that client opened or that
  Control approved. It is on the client-authenticated edge budget and the server-to-server list.
  The response carries no address or link.
- **I-4 (Docs):** password sign-in for the password-less administrator safely refuses
  (`NO_PASSWORD_SET`, decoy hash). Binding by address needs `email_verified`, and the `org` claim
  is Identity's own (`oidc-provider.service.ts:761`).
- **I-5 (Platform):** the Terraform still to write must keep the Work and Docs cloud client secrets
  in Secrets Manager. It must apply `01-createdb.sql` only where `docs-cloud-setup` runs, and must
  never give `TENANT_DIRECTORY_SERVES=ACTIVE_AND_PROVISIONING` to the API.

## Status

Findings sent to the builder thread "Improve the Control website" to fix in the open PRs. Re-review
after the fixes is recommended. Nothing merged or deployed by this review.
