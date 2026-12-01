# Testing: on-demand sessions only (owner decision, 29 Oct 2026: <= US$50 a month). Between
# sessions edge_enabled and services_enabled are false and the database is stopped; the session
# workflow turns them on and off. No secret, credential or tenant data in this file.

environment = "nonprod"
account_id  = "229251310592" # until member accounts exist (owner decision pending)
vpc_cidr    = "10.130.0.0/16"

edge_enabled     = false
services_enabled = false

# Testing's AWS-side shutdown backstop (backstop.tf): every day at 21:00 UTC, EventBridge Scheduler
# stops the database and scales every service to 0. It was off for G3 (owner decision D-4 = B,
# phase 7); this is its separate apply after G3 (13 creates, nonprod readiness phase, 6 Nov 2026).
# No Testing session starts before its first run is verified (report 2026-11-06-nonprod-readiness).
session_backstop_schedule = "cron(0 21 * * ? *)"

hosts = {
  identity    = "id.test.munaxa.com"
  control_api = "control-api.test.munaxa.com"
  operator    = "operator-test.munaxa.com" # DNS only; ALB operator_cidrs + Identity MFA (../../OPERATOR-ACCESS.md §5)
  work        = "work.test.munaxa.com"
  school      = "school.test.munaxa.com"
  docs        = "docs.test.munaxa.com" # Docs recreated in the shared stack (docs.tf); DNS only
}
certificate_domains = ["*.test.munaxa.com", "operator-test.munaxa.com"]

# The operator network (Control ADR-0006; ../../OPERATOR-ACCESS.md §5). Empty here, and with
# operator_access unset, refuses every request to the operator host. Never commit an operator's
# address: the session workflow passes the aws-nonprod-session variable OPERATOR_CIDRS at up.
operator_cidrs = []

# OPTIONAL Cloudflare Access layer (../../cloudflare-access.md); not used by the Testing deployment
# and not required for Control (21 Nov 2026). Without it, Control needs identity_security_config
# with an MFA policy that covers the Control operator role.
# operator_access = { team_domain = "https://<team>.cloudflareaccess.com", audience = "<AUD tag>" }

database_backup_retention_days = 7
database_deletion_protection   = true
log_retention_days             = 14

# The whole map (every key is looked up). Only used while a session is up (services exist only
# then). Y-8 Docs session (report 2026-11-22 file 05 step 20): Identity, Control API and the three
# Docs services, plus the Control portal (24 Nov 2026): Control refused the first Docs credential
# (401), so the owner revokes it and issues a new one in the portal during this session.
desired_counts = {
  identity       = 1
  control-api    = 1
  control-portal = 1
  work-api       = 1
  work-admin     = 1
  school-api     = 1
  school-admin   = 1
  docs-api       = 1
  docs-web       = 1
  docs-scanner   = 1
}

# Docs' API Redis sidecar, the digest Docs Production runs (munaxa-docs launch.auto.tfvars).
docs_redis_image = "public.ecr.aws/docker/library/redis@sha256:c6eabf748fc7a61dbb5a705c78bcf3d6377b1127a97d0ce965c11c44ba46896f"

# Images are set by reviewed PRs after each product's "Publish image" run, by digest only.
# Apply 1 of the first Docs Testing deployment (report 2026-11-23-docs-testing-apply1): Identity at
# 0b94951 (run 45167312831) and Control at 744765d (run 45167349640), published 23 Nov 2026 under the
# TEMPORARY Testing-only OpenSSL exception D-SSL-2026-11 (expires 2026-12-08T00:00:00Z; every digest
# is listed in dssl-exception.tf, so production can never pin it and a Testing `up` is refused after
# the expiry). The 2db6ed9 Identity images are withdrawn. Never the 5277d71 or 5a5994f images. Work,
# School images stay unset here.
# Apply 2 (report 2026-11-23-docs-testing-apply1): Docs at 9348aab (run 45167367972), also published
# 23 Nov under D-SSL-2026-11 (api, web, migrate listed in dssl-exception.tf); the antivirus image passed
# the permanent gate alone. The Docs worker image is not part of this release.
# Identity re-pin 24 Nov 2026: Identity at 6dbf35d (run 45359411701, identity#28: same-origin referrer
# policy, so a browser's sign-in form keeps its Origin), also under D-SSL-2026-11 and listed.
# Identity re-pin 26 Nov 2026 (report 2026-11-25-control-login-redesign, file 01): Identity at 7641300
# (testing-7641300, run 45815404306, identity#31: page CSP so browsers apply the sign-in styles),
# under D-SSL-2026-11 and listed. Replaces the c721a8e Identity digests below in this block.
# Docs re-pin 26 Nov 2026 (report 2026-11-26-docs-library-tree): Docs api, web and migrate at
# 75cdcc3 (testing-75cdcc3, run 45822198363; docs#189 libraries tree, remembered folder, remove a
# chosen file, notifications page; docs#190 approver decision keys; docs#191 Check in from the
# library), under D-SSL-2026-11 and listed. Replaces the cec7bcc Docs digests below in this block.
# Combined re-pin 25 Nov 2026 (report 2026-11-25-combined-testing-rollout): Identity at c721a8e
# (run 45692576016, identity#29 sign-in redesign), Control at 659c8b8 (run 45692524545, control#18
# tenant sightings and control#16 grants fix), Docs api, web and migrate at cec7bcc (run 45692480226,
# docs#184 demo starter command, docs#185 add-document dialog, docs#187 tenant label). Published by
# the release workflows' D-SSL-2026-11 path (grype: libssl3/libcrypto3 3.5.9-r1; the ECR basic scan
# does not report them) and all listed in dssl-exception.tf. The antivirus image is unchanged.
# Work pin 26 Nov 2026 (report 2026-11-26-work-testing-like-docs): Work api, admin and migrate at
# ad96f98 (testing-ad96f98, publish-images-testing.yml after green main CI; work#61 Testing-only
# OpenSSL exception, owner decision 26 Nov 12:35 UTC; work#62 test fix), under D-SSL-2026-11 and
# listed in dssl-exception.tf. Never the withdrawn b490b25 Work images.
# School pin 26 Nov 2026 (report 2026-11-26-school-testing): School api, admin (-nonprod build) and
# migrate at c51dd62 (testing-c51dd62, publish-images-testing.yml; school#35 Testing-only OpenSSL
# exception, owner decision 26 Nov 21:30 UTC), and Identity api and migrate at 101ef90
# (testing-101ef90: identity#32 company sign-in code, #33 Identity as OIDC provider, #34 truthful
# email_verified), all under D-SSL-2026-11 and listed in dssl-exception.tf.
# Control re-pin 29 Nov 2026 (report 2026-11-29-control-credential-delivery): Control api and portal
# at 5c88e86 (testing-5c88e86, publish-images-testing.yml; control#20 credential delivery), under
# D-SSL-2026-11 and listed in dssl-exception.tf. Control migrate stays at 659c8b8 (no schema change).
# Test-school switch 29 Nov 2026 (report 2026-11-29-school-walkthrough-fixes): Identity api and
# migrate at 4ba5568 (testing-4ba5568: invitations #38-#40, organisations as data #42,
# organisation-only bootstrap, two-step step-up and QR code #41) and School api, admin (-nonprod)
# and migrate at 5f90e49 (testing-5f90e49: app access and invitations #36-#38, one-step onboarding
# #41, walkthrough fixes #40), under D-SSL-2026-11 and listed in dssl-exception.tf.
# Latest-main re-pin 30 Nov 2026 (report 2026-11-30-testing-latest-main): every product at its main
# head, from publish-images-testing.yml: Identity api and migrate at e86abe9 (run 46373816202), Control
# api, migrate and portal at b4733e7 (run 46312804046), Docs api, web and migrate at 0fdb7af (run
# 45898656681), Work api, admin and migrate at b7764d1 (run 46377228617), School api, admin (-nonprod)
# and migrate at d581fd2 (run 46374255220), all under D-SSL-2026-11 and listed in dssl-exception.tf.
# One-account roll 30 Nov 2026 (owner card 12:33 UTC): Identity api and migrate at b770a4e (identity#48, run
# 46420043434), Control api, migrate and portal at 3fe205f (control#22 + #23, run 46421561584), Work api,
# admin and migrate at 346ca8b (work#79, run 46421407027), also under D-SSL-2026-11.
# Full re-pin 1 Dec 2026 (report 2026-12-01-openssl-exception-renewal, owner "Go for test" 06:32 UTC): every
# product at its main head after the D-SSL renewal to 8 Dec, from publish-images-testing.yml: Identity api
# and migrate at 5090b68 (run 46568986444), Control api, migrate and portal at 4bdcf7a (run 46569391140),
# Docs api, web, migrate and antivirus at 12b6e07 (run 46570276938; antivirus passes the permanent gate and
# is not listed), Work api, admin and migrate at ba47826 (run 46571287700), School api, admin (-nonprod)
# and migrate at 46940f2 (run 46569731163), all under D-SSL-2026-11 and listed in dssl-exception.tf.
# No setting changes: every new feature that needs one stays off.
# One test company (1 Dec 2026, report 2026-12-01-one-test-company): Identity api and migrate at 02e8463
# (run 46611666239: identity#51 signed-in page after joining, #53 sign-in in the product's look), no
# migration, under D-SSL-2026-11 and listed in dssl-exception.tf.
# Work api and admin at a01a663 (publish run 46614897876): munaxa-work#87 demo loader answers
# Identity's two-step sign-in, #86 sidebar redesign, #85 OpenSSL 3.5.9-r2 pin. work_migrate stays at
# ba47826 (no migration since). Under D-SSL, listed in dssl-exception.tf.
# School api and admin (-nonprod) at 7106ec9 (publish run 46614859437): munaxa-school#45 sign in
# without a school code, #46 Latin Munaxa. school_migrate unchanged (no migration). Listed too.
# Docs sign-in with Munaxa + combined re-pin (1 Dec 2026, report 2026-12-01-docs-sign-in-with-munaxa):
# Identity api at 24f8650 (run 46643625538: identity#54 teal, #55 two-step page colours, #56 admin
# two-step reset and recovery codes page, #57 no organisation box and IDENTITY_OIDC_CLIENT_SECRETS_EXTRA),
# Docs api and web at 4f7cb2e (run 46649624721: docs#198 one-click Munaxa sign-in), Work api and admin
# at e777115 (run 46648182781: work#88, #89), School api and admin (-nonprod) at e587509 (run
# 46642822432: school#47 abyssal teal). No migration since the current migrate pins. All listed in
# dssl-exception.tf.
# Bus tracking (1 Dec 2026, report 2026-12-01-bus-tracking): School api, admin (-nonprod) and migrate
# at 87f4936 (publish run 46668576622: munaxa-school#48 bus trips from the driver's phone, office Live
# buses map, Munaxa Driver and Teacher app sign-in). New migration 20261201140000_bus_trips. Listed in
# dssl-exception.tf.
images = {
  identity_api     = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-identity/api@sha256:17bf77be09339057cfd594921b35d495509133d9be4c429525db732d7363a806"
  identity_migrate = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-identity/migrate@sha256:34e0d9a3d813e7bfcdfeb0a85d99714334797bd72146165c8a7db4e02b6dbd1e"
  control_api      = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-control/api@sha256:e1371aeba6c5a3c06fc8845a827bd699acc40af7a893daba70f31b14b0202fd0"
  control_migrate  = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-control/migrate@sha256:ce0cbec22cdefc8d715bb68be3bb6b17da4c4fd7107371a00cc604c92ab1e05d"
  control_portal   = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-control/portal@sha256:8f5b8d26169840773405ac02e7e45d4e9708d523b0c7e0d9b84d3b0aa3e89029"
  docs_api         = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-docs/api@sha256:1cb99628fec9d90d6c4550ee13feb5823b46c7649534f39806029267dc172921"
  docs_web         = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-docs/web@sha256:1cf57420d86e81cd81efdc6f7e2008b38bced22c35982d2960a7f3840c9221f3"
  docs_antivirus   = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-docs/antivirus@sha256:8366e26c56e36f07dfa00e94d84f04360dc9aceffb71a0e7de4e97fbff6e3911"
  docs_migrate     = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-docs/migrate@sha256:0b224ce02da77fecc58639632b00ea788d72e9150a09d610f1c78ddbcfc59ba6"
  work_api         = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-work/api@sha256:6e7431982263deadf8d30ec8c5ed2e77f1aa09d11eb977da00b5769987dcca82"
  work_admin       = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-work/admin@sha256:75e858ddaaf8e12d1fea531e873d534b743e0b7626f9459e1798ed7cf2a371d8"
  work_migrate     = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-work/migrate@sha256:78cbb75055223d44725aa17b24bde7ed36d8019f86087b2489c6c646b03c8635"
  school_api       = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-school/api@sha256:6c36e786398970b605eaf3f2ecde152e5856f59a5a9f7b0090cf522f4468a15f"
  school_admin     = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-school/admin@sha256:bfd3cae55230a7d892c4c623f8d9f293a9a8f9c184e7929d8081701afffed492"
  school_migrate   = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-school/migrate@sha256:fa6a7307b59ff0ed0d840b97fe954820b7a72f3dd554054282c624e2fad9ded1"
}

# Hardened Identity (AW-01; report 2026-11-11-identity-aw01-remediation). Required by the 2db6ed9
# image: under NODE_ENV=production it refuses to start without MFA_ENCRYPTION_KEYS, a primary kid
# that names an entry of it, and IDENTITY_PASSWORD_RESET=disabled (fixed by the stack). The kid is a
# name, not key material: the operator writes the ring entry "mfa-nonprod-2026-11=<key>" into
# munaxa-nonprod/identity (stage C, MFA custody procedure in the P-5 report), and the key never
# appears here. mfa_policy is "privileged" in Testing (it was "off" until the Work roles needed a
# second factor; the privileged accounts' enrolment and recovery procedure is munaxa-identity
# docs/production-readiness.md section 6).
#
# The Munaxa Work roles are listed too (Work H-5; munaxa-identity ADR-0009, munaxa-work ADR-0081):
# Work refuses its sensitive permissions (pay, payroll, documents, relations, personal details,
# leave records, offers, exports and imports, approval routing, organisation-wide performance, member
# administration) to a session without a second factor, so Identity must ask the holders of the
# roles that reach them at sign-in. Setting this list replaces Identity's own default, so it names
# every role that default names (WORK_PRIVILEGED_ROLES in munaxa-identity
# packages/config/src/work-roles.ts, which a test there derives from Work's own list), staging roles
# and Testing personas included; scripts/aws/connector/test_task_guard.py keeps the two equal. On
# the next apply, those Testing accounts must set up two-step verification at their next sign-in,
# the Testing manager persona among them since the security review of 29 Nov 2026.
identity_security_config = {
  mfa_primary_kid = "mfa-nonprod-2026-11"
  mfa_policy      = "privileged"
  mfa_privileged_roles = [
    "control-operator-admin",
    "control-operator-viewer",
    "work-org-admin",
    "work-hr-admin",
    "work-hr-officer",
    "work-payroll-admin",
    "work-payroll-approver",
    "work-testing-org-admin",
    "work-testing-hr-officer",
    "work-testing-time-leave-officer",
    "work-testing-payroll-preparer",
    "work-testing-payroll-approver",
    "work-testing-recruiter",
    "work-testing-manager",
    "work-staging-operator",
    "work-staging-recruiter",
  ]
}

# Work grants by introspection (work-grant-transport.tf, security review M-6). Step 2 of the rollout,
# 1 Dec 2026: both new images run, so Identity omits Work grants from the token and Work reads them
# from introspection (it already asks on every session check and prefers the answer). Needed because
# embedded grants overflow the 4 KB session cookie for anyone holding several Work roles (the demo
# loader with four Testing personas was refused with session-too-large; report
# 2026-12-01-work-demo-loader-two-step-sign-in). work_token_grants = "refuse" follows separately;
# Work refuses "accept" after the day below. The organisation role API stays disabled until the owner has created Work's product
# credential (owner steps at the top of work-grant-transport.tf).
work_grant_transport = {
  identity_token_product_grants = "omit"
  work_token_grants             = "accept"
  work_token_grants_until       = "2027-01-31"
}
identity_organisation_api = "disabled"

# Testing only: every app shares the organisation munaxa-group (report 2026-12-01-one-test-company),
# so Identity's own sign-in page needs no "Organisation" box. munaxa-identity#53 review (Low): a
# default organisation sends School sign-ins that name no school to it; acceptable here because the
# Testing school is on munaxa-group too. Never set in production.
identity_default_organisation = "munaxa-group"

# Company sign-in (munaxa-identity#32, ADR-0007; munaxa-identity docs/runbooks/sso.md; report
# 2026-11-29-identity-microsoft-sign-in). On 29 Nov 2026 the owner registered Munaxa with Microsoft
# Entra (multitenant) and Google (Web client, External, in production), redirect URI
# https://id.test.munaxa.com/api/auth/sso/callback, and wrote both client secrets into
# munaxa-nonprod/identity with scripts/aws/owner/identity-sso-secrets.sh (version 3a9814de, below).
# The client ids are public. The Identity image (ab390ae) contains identity#32.
identity_sso_config = {
  microsoft_client_id = "2754d556-7349-42b7-8f91-73ba417f1993"
  google_client_id    = "601355653687-v1bo4m6n03lcn51gc9lujrnivo7tn89g.apps.googleusercontent.com"
}

# Self-service password reset (munaxa-identity#36, #37; report 2026-11-29-identity-self-service-
# password-reset; owner 29 Nov 2026: Resend, verified domain mail.munaxa.com). The key is
# IDENTITY_EMAIL_RESEND_API_KEY in munaxa-nonprod/identity (6619f4e2, below); the Identity image
# (testing-c75c3f3) contains #37.
identity_email_config = {
  from_address = "no-reply@mail.munaxa.com"
}

# Docs signs in with Munaxa in one click (owner 1 Dec 2026: "Work and docs asks for organization";
# owner card 11:56 UTC "Yes, do all Testing steps"; report 2026-12-01-docs-sign-in-with-munaxa;
# identity#57, docs#198, platform#274). The Docs tenant munaxa-internal signs in through the
# Identity client docs-munaxa-group (organisation munaxa-group, the one Work and School use), with
# no organisation to type. Its secret is only in munaxa-nonprod/identity-oidc-client-docs
# (CLIENT_SECRETS, created inside AWS by the root connector 1 Dec 2026, value never shown), read by
# Identity as IDENTITY_OIDC_CLIENT_SECRETS_EXTRA and by docs-api as MUNAXA_SIGN_IN_CLIENT_SECRETS.
docs_munaxa_sign_in = { tenant = "munaxa-internal", client_id = "docs-munaxa-group" }

# School signs in through Identity (munaxa-school#32, #33; report 2026-11-26-school-testing). One
# Testing school, munaxa-demo. The client secret is in munaxa-nonprod/identity-oidc-clients
# (operator-created, data.tf) and in the school-api bundle as IDENTITY_SIGN_IN_CLIENT_SECRETS,
# written together inside AWS on 26 Nov 2026 (values never shown).
#
# One Testing company for every app (owner, 1 Dec 2026: "make the test unified for all applications
# like company Munaxa Test"; report 2026-12-01-one-test-company): the Testing school serves the same
# Identity organisation as Docs and Work, munaxa-group, so one sign-in reaches Docs, Work and School
# with no organisation switch. Before (29 Nov) it had its own organisation, munaxa-test-school, which
# stays in Identity unused. It may invite its staff (munaxa-identity#38-#40, munaxa-school#36-#38).
identity_oidc_clients = [{
  client_id     = "school-munaxa-demo"
  organisation  = "munaxa-group"
  redirect_uris = ["https://school.test.munaxa.com/api/v1/auth/identity/callback"]
  }, {
  client_id     = "docs-munaxa-group"
  organisation  = "munaxa-group"
  redirect_uris = ["https://docs.test.munaxa.com/auth/federation/callback"]
}]
identity_oidc_invite_clients = ["school-munaxa-demo"]
school_identity_sign_in      = [{ school = "munaxa-demo", client_id = "school-munaxa-demo", organisation = "munaxa-group" }]

# The Munaxa Teacher and Munaxa Driver phone apps sign in with Munaxa through School, which sends
# the browser back to the app (munaxa-school#48, IDENTITY_APP_REDIRECT_URI). Testing builds use app
# schemes; test_schemes is refused in prod (variables.tf), where only verified https links count.
school_app_sign_in = {
  returns      = ["com.munaxa.teacher://signed-in", "com.munaxa.driver://signed-in"]
  test_schemes = true
}

# The Testing school and its first SchoolAdmin (ops.tf school-provision, munaxa-school#34). The
# administrator's address is only in the one-run secret munaxa-nonprod/school-provision/munaxa-demo.
# After the move to munaxa-group (1 Dec 2026): forget the administrator's munaxa-test-school
# account and invite them into munaxa-group (munaxa-school#38), so their next sign-in connects there.
school_provision = { slug = "munaxa-demo", name = "Munaxa Demo School", invite_admin = true, reconnect_admin = true }

# Work demo starter data (work-demo.tf): the run-only work-demo-account and work-demo-loader tasks.
# Testing only; prod.tfvars never sets it.
work_demo_data_enabled = true

# Identity's cache sidecar: Valkey 8.1.11, linux/amd64 manifest.
valkey_image = "public.ecr.aws/valkey/valkey@sha256:757b7e559b14512bcc252949b13b717385d9381ed42e6b325982d03f4a5c8e8e"

# db-admin's PostgreSQL 16 client: postgres 16.15-bookworm (Docker Official Image), linux/amd64 manifest.
# Only psql runs (entry point sh -c db-bootstrap.sh); no server is started.
postgres_image = "public.ecr.aws/docker/library/postgres@sha256:5983db9a9c6ad225a48a46cfe2e03e6680b1826662befd0465eb05b34cb1c64e"

# db-admin creates the identity and control databases and their roles (Apply 2, C-2). Docs has its own
# docs-db-admin task.
db_bootstrap_products = ["identity", "control", "work", "school"]

# Control C-2 (Apply 2). The licence public key is the public half of the KMS key aws_kms_key.licence
# created by Apply 1 (alias/munaxa-nonprod-control-licence), read with kms:GetPublicKey as
# MunaxaReadOnly; the private half never leaves KMS. Operator identifiers are ids, not secrets.
control_licence_kid              = "control-licence-nonprod-2026-11"
control_licence_public_key       = "-----BEGIN PUBLIC KEY-----\nMFkwEwYHKoZIzj0CAQYIKoZIzj0DAQcDQgAEkgQnIqd/K/RL9xq0h9+EcR0ogRKN\nLwL56mPJSDr1GEl5BiafDGaQxzPzsNSVYnY3cd1qpv4shZY5O+QSOYL+Yg==\n-----END PUBLIC KEY-----"
control_operator_organisation_id = "071d3060-70ac-4017-9ff9-094ff715051e"
control_operator_subjects        = ["ae62eef5-cf65-43c8-83e2-7786d2d5ae87"]

# ES256 (P-256). The public half only (owner generator, 9 Nov); the private half is only in
# munaxa-nonprod/identity.
identity_signing_kid = "identity-nonprod-2026-11"
identity_public_keys = "[{\"kid\":\"identity-nonprod-2026-11\",\"publicKey\":\"-----BEGIN PUBLIC KEY-----\\nMFkwEwYHKoZIzj0CAQYIKoZIzj0DAQcDQgAE1PulSDhEOvX3B61NzQwO20+q4+42\\n0KcstlgmQccrRJy+byuVwhz2HiJp1itFmUBkugYOR087NqwNr2Kowk5fRQ==\\n-----END PUBLIC KEY-----\"}]"

# Bundle version pins (metadata, not secrets). identity-migrate: supplied by the owner on 10 Nov 2026.
# identity: 29 Nov 2026, 6619f4e2 = 3a9814de plus IDENTITY_EMAIL_RESEND_API_KEY (a sending-only Resend
# key for mail.munaxa.com, identity-resend-secret.sh add-key, owner, CloudShell 12:33 UTC).
# identity: 29 Nov 2026, 3a9814de = the stage C version plus IDENTITY_SSO_MICROSOFT_CLIENT_SECRET and
# IDENTITY_SSO_GOOGLE_CLIENT_SECRET (identity-sso-secrets.sh add-key, owner, CloudShell).
# identity: the stage C version (report 2026-11-13-identity-stage-c-cli), which adds MFA_ENCRYPTION_KEYS
# (kid mfa-nonprod-2026-11) to the five earlier values; ad02f18e is its AWSPREVIOUS. Supplied by the
# owner from the stage C output and checked with describe-secret metadata only. db-admin is replaced
# with it (its IDENTITY_APP_URL carries this pin), as envs/nonprod.expected-changes.json declares.
# Apply 2: the five bundles filled by the owner on 22 Nov 2026 (report 2026-11-22-testing-temporary-
# openssl-acceptance file 02 section 3, metadata only). docs-api pinned again on 24 Nov 2026 (runbook
# step 19): the owner issued the Docs Control Plane credential in the Control portal and stored it with
# docs-testing-secrets.sh replace-key CONTROL_PLANE_TOKEN; only the version id was sent (report
# 2026-11-24-control-session-y6). docs-api and docs-provision are replaced with it. Control refused
# that first credential (401 on every entitlements call), so the owner revoked it and issued a new
# one the same day (b313124e). That second copy also lost the token's last character (42 of 43), so
# on 25 Nov 2026 the owner revoked it, issued a third credential, copied it whole and stored it with
# replace-key again; this is the third version (report 2026-11-25-docs-session-y8-completion).
# Work (26 Nov 2026, owner approval 12:40 UTC): both bundles written by the root connector with
# passwords generated in AWS by GetRandomPassword (values never returned; metadata only). work-api's
# CONTROL_PLANE_TOKEN is still the marked placeholder pending-control-credential-<hex>: the owner
# issues the Work credential in the Control portal during a session, and a re-pin to that version follows.
secret_version_ids = {
  identity         = "6619f4e2-acbd-4f97-b499-bb9aa0f306e1"
  identity-migrate = "a3cc6622-df66-4787-bae7-83ccfec56ff4"
  control-api      = "655501d8-19f2-4190-9460-960b6464a1a2"
  control-migrate  = "ee66de8e-9ab8-4f72-8db8-11c631c1e0e0"
  docs-api         = "43690bf5-5c66-4e83-8b21-9263f523816c"
  docs-operator    = "85c17e64-1cec-4edd-80a2-59c5c06306d5"
  docs-migrate     = "b9b569c4-c9d7-49ae-935f-a59ee4da6a14"
  work-api         = "54859853-5a73-45af-be2d-f84ccb3bfc29"
  work-migrate     = "7e14f855-452c-44b1-98e1-78c5c8b77d50"
  # School (26 Nov 2026, owner approval 21:30 UTC): written by the root connector like Work, values
  # generated in AWS and never returned. school-api's CONTROL_PLANE_TOKEN is the marked placeholder
  # until the owner issues the School credential in the Control portal; RESEND_API_KEY is empty
  # (School skips mail). identity-oidc-clients: created by the connector in the same step.
  school-api            = "98f608eb-3f50-4ed8-b01c-73bc96b0247a"
  school-migrate        = "00600322-99b1-49a4-a860-c8f716c6a453"
  identity-oidc-clients = "3e83e65c-8d47-461f-830f-b70110e5e711"
  # Docs sign-in with Munaxa (1 Dec 2026): created by the root connector, value generated in AWS.
  identity-oidc-client-docs = "dbcdf008-eac0-40b2-be22-99afa234375d"
}

# Stage E owner decisions (15 Nov 2026, report 2026-11-15-identity-stage-e-owner-decisions, files 04
# and 05). Each is an apply of its own plan, approved after the owner sees the exact plan.
#
# D-B3: the independent Testing session cleanup (session-cleanup.tf): 8 creates and the backstop
# role's policy update. Needs the bootstrap apply with testing_session_cleanup = true (D-B2) first.
session_cleanup_enabled = true

# D-PIN: the Identity session probe (identity-probe.tf), pinned to the commit that merged PR #130
# and the SHA-256 of infra/aws/stack/supporting/identity-session-probe.mjs at it (fetched from
# raw.githubusercontent.com at that commit and hashed, 15 Nov 2026). 1 create. Throwaway mode
# (identity_probe_account default, owner decision D-BE4). envs/nonprod.stage-e-tasks.json probePin
# holds the same two values (test_task_guard.py keeps them equal).
identity_probe_source = {
  commit = "2f6d44317b921d4cf59649285f2481c8bef9fdb0"
  sha256 = "7254a0bade48dcd3d1d3517a0597181967e4b753b6a5b455b26ff48e13a7e369"
}

# Licence credentials delivered by Control (29 Nov 2026, owner approval 11:43 UTC, report
# 2026-11-29-control-credential-delivery). Each listed product API reads CONTROL_PLANE_TOKEN from its
# own munaxa-nonprod/<service>-control-token secret (current version, no pin), and Control writes a
# newly issued credential of the named Control deployment straight into it (PutSecretValue only, no
# read). Names exactly as on Control's Deployments page. Needs the nonprod boundary's v5 (applied).
control_credential_delivery = {
  docs-api   = "docs-nonprod"
  work-api   = "work-nonprod"
  school-api = "school-nonprod"
}

# The Munaxa Work mobile app in Testing (1 Dec 2026, munaxa-work#90, report
# 2026-12-01-work-mobile-app). Identity's native sign-in for the app's public client: PKCE, no
# secret, and only the verified https App Link on the Work host as its return address. Work admin
# publishes the Testing APK's signing key (apps/mobile/android/testing-signing in munaxa-work) in
# /.well-known/assetlinks.json, so Android hands that link to the app and to nothing else.
identity_native_sign_in = "enabled"
identity_native_clients = [
  { id = "work-mobile", redirect_uris = ["https://work.test.munaxa.com/app/signed-in"] },
]
work_mobile_android_sha256 = [
  "27:90:29:2D:90:58:BF:C0:02:43:AA:E5:D5:5E:D2:43:26:61:C2:7E:71:4A:1E:B7:6B:A8:55:F7:FC:B0:3D:7F",
]
