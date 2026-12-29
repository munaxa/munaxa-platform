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

# The fingerprint Attendance Connector's address (work#170, 15 Dec 2026). Cloudflare proxies it
# (orange cloud, SSL mode Full for this host), so it needs no name on the ACM certificate above.
connector_host = "sync.munaxa.com"

# The Testing ALB's stable name (edge.tf; continuous deployment, 3 Dec 2026). Cloudflare delegates
# it once (four NS records) and the six hosts above are CNAMEs to it, so a session start never needs
# a DNS change again.
edge_dns_name = "testing-edge.munaxa.com"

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

# CONTINUOUS DEPLOYMENT (3 Dec 2026, report 2026-12-03-testing-continuous-deployment): after its first
# run, Testing's images are NOT set here any more. .github/workflows/testing-deploy.yml moves each
# product to its newest published main build and records the pins in the state bucket
# (nonprod/testing-images.json); every nonprod plan passes that file after this one, so it wins.
# The map below is the starting point before the first deployment and the history of earlier pins.
# Until then: images are set by reviewed PRs after each product's "Publish image" run, by digest only.
# History until 1 Dec 2026: every Alpine product image pinned here from 23 Nov to 1 Dec 2026 was
# published under the TEMPORARY Testing-only OpenSSL exception D-SSL-2026-11 (owner decision 22 Nov
# 2026, OpenSSL 3.5.9). Those digests are now in withdrawn-images.tf and can never be pinned again
# (reports 2026-11-22-testing-temporary-openssl-acceptance to 2026-12-01-openssl-exception-renewal).
# Latest versions re-pin (2 Dec 2026, owner "Yes" 05:57 UTC; report 2026-12-02-testing-latest-versions):
# every product at its main head, all built with OpenSSL 3.5.10-r0 and passing the permanent scan gate
# with no exception, from publish-images-testing.yml:
#   Identity api and migrate at c4a8d62 (run 46753489038: identity#58-#61 native sign-in, School app
#     token exchange, OpenSSL 3.5.10, optional two-step);
#   Control api, migrate and portal at 0a60dcf (run 46718999919: control#28 OpenSSL 3.5.10);
#   Docs api, web, migrate and antivirus at dcb4c91 (run 46757399279: docs#199 OpenSSL 3.5.10, #200
#     optional two-step);
#   Work api, admin and migrate at 00899c3 (run 46755721249: work#91-#93 app sign-in, OpenSSL 3.5.10,
#     optional two-step);
#   School api, admin (-nonprod) and migrate at ccba295 (run 46755923593: school#48 bus tracking,
#     #49 OpenSSL 3.5.10, #51 app sign-in, #52 optional two-step).
# Work fix (2 Dec 2026, owner asked "Why the work is empty?" in Testing): Work api, admin and migrate at
#   1d6ea3a (run 46848936792: work#94 Roles and access member list 400 fixed, BusyBox 1.37.0-r32 for
#   CVE-2026-140044).
# BusyBox 1.37.0-r32 (2 Dec 2026, CVE-2026-140044 HIGH, no other change): Identity api and migrate at
#   4d53e0a (run 46849002714); Control api, migrate and portal at 0aec28d (run 46849549362); School
#   api, migrate and admin (-nonprod) at 54b2752 (run 46849188540). Docs unchanged.
# School map (2 Dec 2026, owner card 07:13 UTC): School admin (-nonprod) at 417c7de (run 46830274038:
#   school#50 bus maps from Munaxa's own map, maps.munaxa.com). School api and migrate stay at ccba295.
# Owner test of 3 Dec 2026 (owner "Update everything now", 2 Dec 20:13 UTC; report
#   2026-12-02-testing-update-for-owner-test): every product at its main head, from
#   publish-images-testing.yml. Identity api and migrate at ca6c973 (run 46952310338: identity#62-#67,
#   app account and sessions, employee numbers and setup codes, HR logins, leave and doctor roles);
#   Work api, admin and migrate at 622d81f (run 46956027920: work#96-#105, payroll in the app, HR
#   logins, admin restyle, clock-in geofence, leave steps and documents, overtime and reimbursement
#   claims); School api, admin (-nonprod) and migrate at 8254cd5 (run 46940199859: school#53-#58,
#   staff without email, hand-ins, class pages and lesson plans, absence alert). Control (0aec28d)
#   and Docs (dcb4c91) are already at their main heads.
# Owner test of 3 Dec 2026 afternoon (owner "merge all PRs and make sure all fixes and features will be
#   in Testing, also the map view", 13:09 UTC): Work api, admin and migrate at 2f5d5c8 (work#106 people
#   search, names instead of IDs, searchable manager, employee photo and list, #107 photo review fixes,
#   #108 New employee in three steps, #109 salary viewer role, #110 map shown); Identity api and migrate
#   at d5e2c0a (identity#68 work-salary-viewer role); School api, admin (-nonprod) and migrate at
#   14c8125 (school#59 SalaryViewer role, #60 bus map shown). Control and Docs unchanged.
images = {
  identity_api         = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-identity/api@sha256:ca09057ee5904bd1dc10467c24c1de664254da0f8c08bda6c4661f6a8c8f311e"
  identity_migrate     = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-identity/migrate@sha256:b0eb30ee57d315e4eed164cf981514a8eeb7c9476dc0b6b0d169387d4e1d8f0c"
  control_api          = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-control/api@sha256:4e128f56dafedbe216a51ac7add23263d914242394e501f6ba25726a46ef0edb"
  control_migrate      = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-control/migrate@sha256:31439e489b75dd182715ab148956de5e8cf566792e6b01c1b93b8815a2af786a"
  control_portal       = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-control/portal@sha256:df1f4f9d414799363efb91aa377a58737b74d9ce1de2be5202d6223d69f48eb1"
  docs_api             = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-docs/api@sha256:3663490119bda342fc588de2f0c162deb2b89427a05def40d2c9e2eac51a323a"
  docs_web             = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-docs/web@sha256:03834bbdc234c7f76e5fa3269090ba171ff2b8ff5767b6118c1955441b65813e"
  docs_antivirus       = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-docs/antivirus@sha256:ccf6f8b371e105a0e58cceef3e244e24975b10a7166fd55ed312a32cea030d7e"
  docs_migrate         = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-docs/migrate@sha256:3c5ab0c0f3460900e7a2dafe4f0e025d02dc3621e5d2d44215536d078a9b04e6"
  work_api             = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-work/api@sha256:061328b349c6578c1e0e260d4545200a9d652ed5c47818c2cf206f9fb63c7097"
  work_admin           = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-work/admin@sha256:e23634e7d92caa7036d662fda42987fd2c98691409bb67145e0b2a8cee0e083e"
  work_employee_portal = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-work/employee-portal@sha256:d17af22587f421895dc07b05684550d9189bbf99bb43e9d6da7a4dce885666f9"
  work_manager_portal  = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-work/manager-portal@sha256:ac6ac7579a69d5f98081605fb81f41bd484531118ee4e8a03babb4253a2b2157"
  work_migrate         = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-work/migrate@sha256:1358080e96b4ec6e91bd48a898ccd8084dec71e94728e8a8bf6b98702a5e1171"
  school_api           = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-school/api@sha256:5db774be57c793a06b948146d7eaaf5628c38688282d317f95901bd9e8341328"
  school_admin         = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-school/admin@sha256:efb2de9481150b4394c2eb75677a6e35f13ea4fd667aa56da888af912e969d6e"
  school_migrate       = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-school/migrate@sha256:d2cecd19bdab172634e24043ce03d4830dfb74768ca346beb45398c28228181b"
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
# Two-step is the person's own choice for customers (owner, 1 Dec 2026; munaxa-identity ADR-0014,
# munaxa-work ADR-0081 as amended): Work, School and Docs no longer require it of any customer role,
# and anyone can turn it on in the apps. Munaxa's own staff on the Control console still must use it
# (owner decision, same day), so only the Control operator roles are listed. Until 1 Dec the Work
# roles and Testing personas were listed here too. Setting this list replaces Identity's own
# default; scripts/aws/connector/test_task_guard.py keeps it equal to the Stage E task expectation.
identity_security_config = {
  mfa_primary_kid = "mfa-nonprod-2026-11"
  mfa_policy      = "privileged"
  mfa_privileged_roles = [
    "control-operator-admin",
    "control-operator-viewer",
  ]
}

# Work grants by introspection (work-grant-transport.tf, security review M-6). Step 2 of the rollout,
# 1 Dec 2026: both new images run, so Identity omits Work grants from the token and Work reads them
# from introspection (it already asks on every session check and prefers the answer). Needed because
# embedded grants overflow the 4 KB session cookie for anyone holding several Work roles (the demo
# loader with four Testing personas was refused with session-too-large; report
# 2026-12-01-work-demo-loader-two-step-sign-in). work_token_grants = "refuse" follows separately;
# Work refuses "accept" after the day below. The organisation role API stays disabled until the owner has created Work's product
# credential (owner steps at the top of work-grant-transport.tf); enabled 3 Dec 2026 (pins below).
work_grant_transport = {
  identity_token_product_grants = "omit"
  work_token_grants             = "accept"
  work_token_grants_until       = "2027-01-31"
}
identity_organisation_api = "enabled"

# Testing only: every app shares the organisation munaxa-group (report 2026-12-01-one-test-company),
# so Identity's own sign-in page needs no "Organisation" box. munaxa-identity#53 review (Low): a
# default organisation sends School sign-ins that name no school to it; acceptable here because the
# Testing school is on munaxa-group too. Never set in production.
identity_default_organisation = "munaxa-group"

# Websites sign out after 1 hour without use (owner decision 7 Dec 2026, was Identity's 15 minutes).
identity_session_idle_timeout = "1h"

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

# Control's reminder emails, 30 and 7 days before a cancelled customer's data is deleted (owner
# 20 Dec 2026: "Do the resend issue and publish"). No deletion is handed out until the 7-day email went
# out. The key is CONTROL_EMAIL_RESEND_API_KEY in control-api version 8be4c6f6 (pinned below).
control_email_config = {
  from_address = "no-reply@mail.munaxa.com"
}

# Docs email (20 Dec 2026, owner "Fix it"): the real Resend key is now in docs-api f50731ca. Send from the
# domain verified in Resend (mail.munaxa.com), not the default notify.munaxa.com.
docs_mail_from_address = "docs@mail.munaxa.com"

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

# Docs and Work make a new cloud customer by themselves from Control's New customer (owner 17 Dec
# 2026 "Build it now", 18 Dec "Setup aws"; cloud-setup.tf; report 2026-12-18-docs-work-cloud-setup-aws).
# Each product's own Identity client serving organisation *. Their secrets were created inside AWS by
# the root connector on 18 Dec 2026 (values generated by GetRandomPassword, never shown): pinned below.
# School joins on 24 Dec 2026 (owner: "a school cannot yet be created from Control in our cloud"):
# client school-nonprod; all three cloud secrets were written again inside AWS that day so Identity's
# joined list holds the new School secret (values generated in AWS, never shown): pinned below.
cloud_setup = { work_client_id = "work-nonprod", docs_client_id = "docs-nonprod", school_client_id = "school-nonprod" }

# School's 90-day deletion task (data-deletion.tf; owner 24 Dec 2026).
school_data_deletion = true

# The Munaxa Teacher and Munaxa Driver phone apps' browser sign-in fallback (Microsoft or Google, and
# first-time two-step setup) returns through School to the app (munaxa-school#48,
# IDENTITY_APP_REDIRECT_URI; owner yes 2 Dec 2026 for bus tracking). Testing builds use app schemes;
# test_schemes is refused in prod (variables.tf), where only verified https links count.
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
# school-api: 26 Dec 2026, 0deb44c4 = 98f608eb plus FCM_SERVICE_ACCOUNT_JSON (the key of the service
# account munaxa-school-push, School's own Firebase project munaxa-school; school-fcm-secret.sh
# add-key, owner, CloudShell 11:12 UTC; key file deleted, only the version id was sent). Needed by
# school_push_notifications = true below.
# work-api: 5 Dec 2026, f3eaaee9 = a027bba0 plus FCM_SERVICE_ACCOUNT_JSON (the key of the Firebase
# service account munaxa-work-push, Firebase project munaxa-work; work-fcm-secret.sh add-key, owner,
# CloudShell 19:29 UTC; key file deleted, only the version id was sent; report
# 2026-12-05-work-push-notifications). Needed by work_push_notifications = true below.
# identity and work-api: 3 Dec 2026, ee802a9a = 6619f4e2 plus IDENTITY_PRODUCT_CREDENTIAL_WORK, and
# a027bba0 = 54859853 plus IDENTITY_PRODUCT_CREDENTIAL (the same generated value; work-product-credential.sh
# add, owner, CloudShell 11:59 UTC; only the version ids were sent). With identity_organisation_api =
# "enabled" this turns on Work's Employee login and Roles and access (report
# 2026-12-02-testing-update-for-owner-test).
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
  identity         = "ee802a9a-4f60-465c-8b86-c17f283474d6"
  identity-migrate = "a3cc6622-df66-4787-bae7-83ccfec56ff4"
  control-api      = "8be4c6f6-fdc1-4561-b7ee-a60c511a2ab6" # 20 Dec: + CONTROL_EMAIL_RESEND_API_KEY (copied from identity ee802a9a)
  control-migrate  = "ee66de8e-9ab8-4f72-8db8-11c631c1e0e0"
  docs-api         = "f50731ca-1f5a-4296-a4d1-4c5992fc48cd" # 20 Dec: real MAIL_RESEND_API_KEY (copied from identity ee802a9a), was the pending placeholder
  docs-operator    = "85c17e64-1cec-4edd-80a2-59c5c06306d5"
  docs-migrate     = "b9b569c4-c9d7-49ae-935f-a59ee4da6a14"
  work-api         = "f3eaaee9-37a0-409e-833f-fbd81b03cab5"
  work-migrate     = "7e14f855-452c-44b1-98e1-78c5c8b77d50"
  # School (26 Nov 2026, owner approval 21:30 UTC): written by the root connector like Work, values
  # generated in AWS and never returned. school-api's CONTROL_PLANE_TOKEN is the marked placeholder
  # until the owner issues the School credential in the Control portal; RESEND_API_KEY is empty
  # (School skips mail). identity-oidc-clients: created by the connector in the same step.
  school-api            = "0deb44c4-4ee6-401b-96a6-37d9d7287301" # 26 Dec: 98f608eb plus FCM_SERVICE_ACCOUNT_JSON (School push)
  school-migrate        = "00600322-99b1-49a4-a860-c8f716c6a453"
  identity-oidc-clients = "3e83e65c-8d47-461f-830f-b70110e5e711"
  # Docs sign-in with Munaxa (1 Dec 2026): created by the root connector, value generated in AWS.
  identity-oidc-client-docs = "dbcdf008-eac0-40b2-be22-99afa234375d"
  # Docs, Work and School cloud setup: created by the root connector on 18 Dec 2026, written again
  # with School's client on 24 Dec 2026; values generated in AWS, never shown.
  identity-oidc-cloud-clients = "b1ef073a-2de3-4be3-98b3-92a5efac97a6"
  work-cloud-setup-client     = "c65f9090-93bb-4733-ab5f-1b99cd918dc9"
  docs-cloud-setup-client     = "423dba7a-5c60-4555-8bea-86b618dd8291"
  school-cloud-setup-client   = "2b248bd9-4971-4172-b6ec-0f8230c45fd6"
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
#
# The Munaxa Teacher and Munaxa Driver apps (2 Dec 2026, munaxa-identity#60 ADR-0013, munaxa-school#51,
# report 2026-12-02-testing-latest-versions): school-mobile signs in on the app's own screen, and
# School's server (its confidential client school-munaxa-demo) exchanges that sign-in once for its own
# School session. Same claimed https return link pattern on the School host. School's cloud client
# school-nonprod (every cloud school's organisation, e.g. Al Nakheel Test School) exchanges it too:
# without it only munaxa-demo staff could sign in to the School staff apps (owner test, 29 Dec 2026).
identity_native_clients = [
  { id = "work-mobile", redirect_uris = ["https://work.test.munaxa.com/app/signed-in"] },
  { id = "school-mobile", redirect_uris = ["https://school.test.munaxa.com/app/signed-in"], exchange_clients = ["school-munaxa-demo", "school-nonprod"] },
]
work_mobile_android_sha256 = [
  "27:90:29:2D:90:58:BF:C0:02:43:AA:E5:D5:5E:D2:43:26:61:C2:7E:71:4A:1E:B7:6B:A8:55:F7:FC:B0:3D:7F",
]

# Passkeys (14 Dec 2026, munaxa-identity#79/#81 ADR-0018, munaxa-work#168, munaxa-school#62; report
# 2026-12-14-munaxa-passkeys): Identity's passkey routes, the Work Android app on its own screen with
# the Testing key above, and the Work and operator hosts as related origins. Takes effect at the next
# Testing start, with Identity at aff1e6b or later (not applied: Testing is off until the owner says start).
identity_passkeys = true

# Work push notifications (munaxa-work ADR-0089, work-push.tf; owner request and decision of 5 Dec
# 2026, Firebase Cloud Messaging directly): work-api sends pushes for leave and claim requests and
# approvals. The key is already in work-api version f3eaaee9 (pinned above), and Work images from
# 178e575 on (published 5 Dec 19:15 UTC) contain the feature; testing-deploy.yml moves Testing to them.
work_push_notifications = true

# School phone notifications (school-push.tf; owner request of 26 Dec 2026, munaxa-school#79): the
# key is in school-api version 0deb44c4 (pinned above). School images from 4c8b92c on send pushes
# whenever the key is present; Testing app builds from munaxa-school#80 on register for them.
school_push_notifications = true

# Driver app road directions through Amazon Location routes (platform#591, owner decision 27 Dec 2026).
school_bus_directions = true

# Draw best route in the School office through Amazon Location (platform#596, owner decision 27 Dec 2026).
school_bus_route_planner = true

# Warnings when the database fills up or runs hot (app-alarms.tf, owner 24 Dec 2026). On-demand
# Testing gets the database alarms only; the email subscription to the alerts topic is an operator
# action after the apply.
app_alarms = true
