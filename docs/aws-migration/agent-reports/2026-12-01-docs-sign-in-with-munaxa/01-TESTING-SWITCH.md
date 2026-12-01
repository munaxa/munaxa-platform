# Docs signs in with Munaxa in Testing: combined pin (1 Dec 2026)

Owner approval: decision card 11:56 UTC "Yes, do all Testing steps". At 11:58 UTC the owner said
Testing should be shut down and "when test it again it should have all requested done", so this
one apply also carries the other threads' finished work. It is applied while Testing is down.

## Done inside AWS (root connector, 1 Dec 2026 ~12:00 UTC)

- Secret `munaxa-nonprod/identity-oidc-client-docs` created, KMS `alias/munaxa-nonprod-data`,
  tags Project/Environment/ManagedBy/Stack like `identity-oidc-clients`. Value
  `{"CLIENT_SECRETS":"docs-munaxa-group=<64 letters and digits>"}` made with
  `GetRandomPassword` inside the connector sandbox and written with `CreateSecret` in the same
  script; only the ARN and version id were returned. Version
  `dbcdf008-eac0-40b2-be22-99afa234375d`. No `GetSecretValue` was called.

## This PR (stack-nonprod)

| Setting | Value |
|---|---|
| `docs_munaxa_sign_in` | `{ tenant = "munaxa-internal", client_id = "docs-munaxa-group" }` |
| `identity_oidc_clients` | adds `docs-munaxa-group`, organisation `munaxa-group`, `https://docs.test.munaxa.com/auth/federation/callback` |
| `secret_version_ids` | adds `identity-oidc-client-docs = dbcdf008-...` |
| Identity api | `testing-24f8650` (identity#54 teal, #55 two-step page colours, #56 admin two-step reset + recovery codes page, #57 no organisation box + extra client secrets) |
| Docs api, web | `testing-4f7cb2e` (docs#198 one-click Munaxa sign-in) |
| Work api, admin | `testing-e777115` (work#88 two-step link names Work, #89 admin reset button) |
| School api, admin | `testing-e587509` (school#47 abyssal teal) |

Migrate images are unchanged: no migration since the current pins (checked with the GitHub
compare API for each product). Every new Alpine image is listed in `dssl-exception.tf`.

The Terraform rule that an inviting client (School) must be alone in its Identity organisation is
removed: Identity itself stopped refusing it with ADR-0010 (one account, many organisations), and
the Testing school shares `munaxa-group` with Docs. Docs keeps just-in-time accounts off for
Munaxa sign-in, so a School invitation does not create Docs access; Docs still needs the person to
be a Docs user of `munaxa-internal`.

Stage E manifest (`nonprod.stage-e-tasks.json`, `e1-task-guard.py`) follows: the Identity image in
identity, bootstrap and probe, the School image in school-provision, the second OIDC client in
`IDENTITY_OIDC_CLIENTS`, and the new `IDENTITY_OIDC_CLIENT_SECRETS_EXTRA` secret reference.

Expected plan (`nonprod.expected-changes.json`): 13 task definitions replaced (identity,
identity-bootstrap, identity-probe, work-demo-account, work-api, work-admin, work-demo-loader,
school-api, school-admin, school-provision, docs-api, docs-web, docs-provision) and 2 IAM policies
updated in place (Identity and docs-api execution roles may read the new secret; the nonprod
workload boundary already allows `munaxa-nonprod/*`). No create, no destroy, no service or ALB
change. It is combined with platform#272 (Work demo thread: `identity_token_product_grants`,
`identity_default_organisation`), which changes only the Identity task definition already listed.

Local checks: `terraform test` 157 passed, 0 failed; connector script tests 164 passed.

## After the apply

At the next Testing start, sign in to `https://docs.test.munaxa.com` with "Sign in with Munaxa":
one button, no organisation. The owner's Docs account in `munaxa-internal` is linked on the first
sign-in by its verified email.

## Applied (1 Dec 2026)

- platform#278 merged `6e007af`. Apply run
  [46655751464](https://github.com/munaxa/munaxa-platform/actions/runs/46655751464): the owner
  approved the plan and the apply. Plan: 0 to add, 2 to change, 13 to replace, 0 to destroy;
  "The plan matches the declared changes exactly (15 resource action(s))". Apply job succeeded.
- Checked in AWS afterwards (DescribeTaskDefinition, registered 13:30:51 UTC):
  identity rev 13 has both clients in `IDENTITY_OIDC_CLIENTS`, `IDENTITY_DEFAULT_ORGANISATION=munaxa-group`
  and the `IDENTITY_OIDC_CLIENT_SECRETS_EXTRA` reference; docs-api rev 11 has
  `MUNAXA_SIGN_IN_ISSUER=https://id.test.munaxa.com`, `MUNAXA_SIGN_IN_TENANTS=munaxa-internal=docs-munaxa-group`
  and the `MUNAXA_SIGN_IN_CLIENT_SECRETS` reference; docs-web rev 7, work-api rev 7, school-api rev 6
  run the new images.
- Testing stays down (applied while down, as asked). The one-click Docs sign-in is checked at the next
  start; the Work demo thread loads its demo company after that start.
