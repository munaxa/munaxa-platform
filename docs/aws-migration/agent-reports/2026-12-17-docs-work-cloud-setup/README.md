# Docs and Work make a new cloud customer by themselves (17 Dec 2026)

Thread "Improve the Control website". Owner (Tamer), 17 Dec 2026:

- picked **"Build it now"**: Docs and Work make the customer's cloud space themselves, like School;
- picked **"Work now, Docs next"**;
- then: "Dont ask me, always choose the best practice and recommended, dont stop until finish".

**Status: built and tested, nothing merged, nothing deployed.** Testing stays off.

## What a new customer gets now

In Control, "New customer", Munaxa cloud: School, Work and Docs each make the customer's own space by
themselves. Each one also sends the administrator an email to set their own password. Each reports
back to Control, which links the space to the customer and starts the plan. Before this, only School
could do that. Work and Docs needed an operator to run several technical steps by hand, and Docs
needed a restart.

## Pull requests

| Repo | PR | What |
| --- | --- | --- |
| munaxa-identity | [#85](https://github.com/munaxa/munaxa-identity/pull/85) | `POST /api/auth/oidc/work-owner`: Work's cloud client makes the company's first administrator (Work roles, account with no known password, `work-org-admin`, invitation). Shared with the operator command (`account/work-owner.ts`). Refuses a second administrator. |
| munaxa-work | [#187](https://github.com/munaxa/munaxa-work/pull/187) | `CloudSetupWorker` (`WORK_CLOUD_SETUP=enabled`) polls Control, then: organisation, owner, company. The company is made by migration `20261218100000`: `app_set_up_cloud_tenant`, `SECURITY DEFINER`, adds only, and is safe to repeat. Then it reports back. |
| munaxa-docs | [#203](https://github.com/munaxa/munaxa-docs/pull/203) | ADR-0027 (summary below). |
| munaxa-control | [#31](https://github.com/munaxa/munaxa-control/pull/31) (commits `8ce8e8f`, `03d95db`) | New customer offers the Munaxa cloud for School, Work and Docs. |

ADR-0027 (munaxa-docs#203) in short:

- **Cloud tenant directory.** It holds no secret and is read without a restart.
- **`docs-cloud-setup` task.** It runs these steps in order:
  1. creates the Identity organisation;
  2. adds the directory row;
  3. runs `CREATE DATABASE` for the customer's own database;
  4. migrates it with `migrate-tenants.mjs`;
  5. provisions it with the real service;
  6. sets the row ACTIVE;
  7. sends the Identity invitation;
  8. reports back to Control.
- **Munaxa sign-in per organisation.** Docs sends `organization=` and checks the ID token's `org`
  claim. A token from another organisation is refused as `ORGANISATION_MISMATCH`.
- **First administrator with no password.** The account is bound at first sign-in by the verified
  address.

## Security choices

- **Credentials stay with the background job.** The Docs API never gets the owner credential or
  CREATEDB (ADR-0021 §3). It reads the directory as `edms_app`, read only. Only the separate
  `docs-cloud-setup` task holds them.
- **Work never gives its app role write access to tenant bindings.** One `SECURITY DEFINER` function
  only adds a new binding and member. It refuses another company's organisation or person. It was
  tested as a non-superuser owner under forced RLS.
- **Multi-organisation clients are checked both ways.** Identity serves only organisations that
  client made or was approved for (Control's signed approval, ADR-0011). Docs checks the `org`
  claim, so one customer's people cannot enter another customer's Docs.
- **No password is typed, stored or logged anywhere.** Administrators choose their own password
  from Identity's email.

## Checks run

- **Identity:**
  - typecheck and lint clean;
  - integration 764/764, including new `oidc-work-owner` (5) and `work-customer-create` (8).
- **Work:**
  - typecheck 56/56;
  - API 1518/1518;
  - `cloud-setup-tenant` integration (6, non-superuser owner);
  - worker spec (7);
  - migration safety pass.
- **Docs:**
  - typecheck clean, lint and prettier clean on changed files;
  - unit 1,101, plus registry (7), setup worker (12) and config (2);
  - identity integration 196/196, including new `munaxa-cloud-sign-in` (5).
- **Control portal:** tsc and eslint clean, 71 tests.
- **Live check, Work** (real Identity server and real Work database):
  - pass 1 made the company and reported `done / invited`;
  - a retry gave the same company and reported `recently`;
  - a second owner was refused with `ADMINISTRATOR_EXISTS`.
- **Live check, Docs** (real Identity, a stand-in for Control, the built task):
  - made the organisation and the directory row;
  - made database `docs_acme-docs`, owned by `edms_owner`;
  - applied 34 migrations and the post-migration SQL;
  - created the admin with no password and sent Identity's invitation email;
  - reported `done / invited`;
  - the API then served the new customer without a restart.

## Not done, and why

- **AWS settings (platform Terraform).** No PR yet. Terraform cannot be checked from this session:
  the provider registry is blocked, so `terraform validate` and the stack tests cannot run. An
  unvalidated infra change is not best practice. It is done with the next Testing start, which also
  needs the owner's yes. What it must add:
  - **Identity:**
    - clients `work-<env>|*` and `docs-<env>|*`, with secrets;
    - both clients in `IDENTITY_OIDC_ORGANISATION_CLIENTS` and `IDENTITY_OIDC_INVITE_CLIENTS`;
    - the variable's organisation check must accept `*`.
  - **Work:** `WORK_CLOUD_SETUP=enabled`, `WORK_CLOUD_SETUP_CLIENT_ID` and `_SECRET`.
  - **Docs:**
    - a `docs_directory` database (`infra/sql/directory`) and `ALTER ROLE edms_owner CREATEDB`
      (`infra/sql/cloud-setup/01-createdb.sql`);
    - for the API: `TENANT_DIRECTORY_URL` and `MUNAXA_SIGN_IN_CLOUD_CLIENT`;
    - catalogue `defaults` templates for database, storage prefix and search index;
    - one `docs-cloud-setup` ECS service using the API image, command
      `node apps/api/dist/cloud-setup.js`, with `DOCS_CLOUD_SETUP_*` secrets and RDS access.
- **Merging and deploying.** The PRs wait for the owner's go (standing rule: no merge of code PRs
  without his ask).
- **Independent security review.** Not done yet. Recommended before merge, as for earlier features.
- **Image builds.** If an image build fails on the busybox/Node pins, see report
  2026-12-17-image-build-busybox-node-vite. That failure is not caused by these PRs.
