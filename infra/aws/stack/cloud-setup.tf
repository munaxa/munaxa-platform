# Docs and Work make a new cloud customer by themselves (cloud_setup; owner decisions of 17 Dec 2026,
# report 2026-12-17-docs-work-cloud-setup): Control's New customer records an onboarding, and each
# product picks it up, asks Identity for the customer's organisation and first administrator, makes
# the customer's company (Work) or database (Docs), and reports back to Control. Like School.
#
# | Piece                  | What it gets here                                                       |
# | ---------------------- | ----------------------------------------------------------------------- |
# | Identity               | two more OIDC clients serving organisation * (one per product), listed  |
# |                        | as organisation-creating and inviting clients; their secrets as          |
# |                        | IDENTITY_OIDC_CLIENT_SECRETS_CLOUD                                       |
# | work-api               | WORK_CLOUD_SETUP=enabled, its client id and secret (the setup worker     |
# |                        | runs inside the API)                                                     |
# | docs-api               | the directory database by name, the cloud customers' database template, |
# |                        | its cloud client and secret (Munaxa sign-in for directory customers)     |
# | docs-cloud-setup       | one long-running task (the API image, apps/api/dist/cloud-setup.js):     |
# |                        | polls Control, creates and migrates the customer's database, provisions |
# | docs-db-admin          | adds CREATEDB to edms_owner and the directory database edms_directory    |
# | school-api             | with school_client_id: SCHOOL_ONBOARDING=enabled and its client as the  |
# |                        | deployment's (IDENTITY_SIGN_IN_DEPLOYMENT_CLIENT); the onboarding worker |
# |                        | runs inside the API, as it does outside AWS (munaxa-school onboarding/) |
# | school-cloud-deletion  | with school_data_deletion: the School API image, dist/deletion.js       |
#
# No new copy of a database password anywhere (munaxa-docs#204): Docs reaches the directory and the
# customers' databases with the roles it already holds (DATABASE_URL, and the owner's
# DATABASE_MIGRATION_URL for the setup task), with only the database name swapped.
#
# The three client secrets are written inside AWS by the operator, never by Terraform (the deployer
# may not write secret values, bootstrap iam.tf), each a value generated in AWS and never returned:
#
# | Secret                                  | JSON key       | Value                                   |
# | --------------------------------------- | -------------- | --------------------------------------- |
# | <env>/identity-oidc-cloud-clients       | CLIENT_SECRETS | <work id>=<A>,<docs id>=<B> (Identity)  |
# | <env>/work-cloud-setup-client           | CLIENT_SECRET  | <A> (work-api)                          |
# | <env>/docs-cloud-setup-client           | CLIENT_SECRETS | <docs id>=<B> (docs-api, the task)      |
# | <env>/school-cloud-setup-client         | CLIENT_SECRETS | <school id>=<C> (school-api, deletion)  |
#
# With school_client_id the joined Identity secret also holds <school id>=<C>.
#
# Each product reads only its own; Identity reads the joined one. Terraform reads their metadata
# only (DescribeSecret) and pins each version through secret_version_ids (keys as the secret names
# without the prefix). Rotate by writing all three again and re-pinning.
#
# The setup task holds the schema owner's credential with CREATEDB, so its network is only what the
# service module gives every task: 5432 to the database security group and 443 out (Control,
# Identity, ECR, Secrets Manager, logs), no other port (munaxa-docs ADR-0027, review L-6). Work's
# worker still uses the work_app role (review L-1, partly fixed: the company function accepts only
# an https issuer, and Work trusts only its own PLATFORM_AUTH_ISSUER); its own role is a follow-up.

locals {
  cloud_setup_on = var.cloud_setup != null
  # School's part needs the School API in this stack and its own client id.
  school_cloud_on = local.cloud_setup_on && try(var.cloud_setup.school_client_id, null) != null && local.defined.school_api

  # Docs: fixed names, edms_ prefixed so docs-db-admin's backup-role check (R-14) covers them.
  docs_directory_database      = "edms_directory"
  docs_cloud_database_template = "edms_cloud_{slug}"

  # Identity: the products' own multi-organisation clients. Work never signs anybody in through its
  # client (it calls the organisation, account and work-owner routes), but Identity requires a
  # redirect URI for every client: this one is a path Work does not serve, so a code sent there is
  # never read, and it could not be redeemed without the secret anyway.
  cloud_oidc_clients = concat(local.cloud_setup_on ? [
    { client_id = var.cloud_setup.work_client_id, organisation = "*", redirect_uris = ["https://${var.hosts.work}/oidc/not-used"] },
    { client_id = var.cloud_setup.docs_client_id, organisation = "*", redirect_uris = ["https://${var.hosts.docs}/auth/federation/callback"] },
    ] : [], local.school_cloud_on ? [
    { client_id = var.cloud_setup.school_client_id, organisation = "*", redirect_uris = ["https://${var.hosts.school}/api/v1/auth/identity/callback"] },
  ] : [])
  cloud_client_ids = [for c in local.cloud_oidc_clients : c.client_id]

  # Each secret's name (without the environment prefix) and the JSON key its reader takes.
  cloud_secret_keys = merge({
    identity-oidc-cloud-clients = "CLIENT_SECRETS"
    work-cloud-setup-client     = "CLIENT_SECRET"
    docs-cloud-setup-client     = "CLIENT_SECRETS"
  }, local.school_cloud_on ? { school-cloud-setup-client = "CLIENT_SECRETS" } : {})
}

data "aws_secretsmanager_secret" "cloud_setup" {
  for_each = local.cloud_setup_on ? local.cloud_secret_keys : {}
  name     = "${local.prefix}/${each.key}"
}

locals {
  cloud_secret = {
    for name, key in local.cloud_secret_keys : name => {
      secret_arn = data.aws_secretsmanager_secret.cloud_setup[name].arn
      key        = key
      version_id = lookup(var.secret_version_ids, name, "")
    } if local.cloud_setup_on
  }

  identity_cloud_secrets = local.cloud_setup_on ? [merge(local.cloud_secret["identity-oidc-cloud-clients"], { name = "IDENTITY_OIDC_CLIENT_SECRETS_CLOUD" })] : []

  work_cloud_environment = local.cloud_setup_on ? {
    WORK_CLOUD_SETUP           = "enabled"
    WORK_CLOUD_SETUP_CLIENT_ID = var.cloud_setup.work_client_id
  } : {}
  work_cloud_secrets = local.cloud_setup_on ? [merge(local.cloud_secret["work-cloud-setup-client"], { name = "WORK_CLOUD_SETUP_CLIENT_SECRET" })] : []

  docs_cloud_environment = local.cloud_setup_on ? {
    TENANT_DIRECTORY_DATABASE      = local.docs_directory_database
    TENANT_CLOUD_DATABASE_TEMPLATE = local.docs_cloud_database_template
    MUNAXA_SIGN_IN_ISSUER          = local.https.identity
    MUNAXA_SIGN_IN_CLOUD_CLIENT    = var.cloud_setup.docs_client_id
  } : {}
  docs_cloud_secrets = local.cloud_setup_on ? [merge(local.cloud_secret["docs-cloud-setup-client"], { name = "MUNAXA_SIGN_IN_CLIENT_SECRETS_CLOUD" })] : []

  # School: the onboarding worker in school-api (Control's New school), as its own client. School
  # reads the secret beside its bundle's per-school client secrets (munaxa-school
  # IDENTITY_SIGN_IN_CLIENT_SECRETS_CLOUD).
  school_cloud_environment = local.school_cloud_on ? {
    SCHOOL_ONBOARDING                  = "enabled"
    IDENTITY_SIGN_IN_DEPLOYMENT_CLIENT = var.cloud_setup.school_client_id
  } : {}
  school_cloud_secrets = local.school_cloud_on ? [merge(local.cloud_secret["school-cloud-setup-client"], { name = "IDENTITY_SIGN_IN_CLIENT_SECRETS_CLOUD" })] : []

  # docs-db-admin, as the RDS master user, before its backup-role check: the owner may create a
  # customer's database (munaxa-docs infra/sql/cloud-setup), and the directory database exists,
  # owned by edms_owner and closed to every role but Docs' own. Its table and edms_app's SELECT are
  # the setup task's (munaxa-docs infra/sql/directory, applied at each start).
  docs_dbadmin_cloud_sql = local.cloud_setup_on ? [
    "ALTER ROLE edms_owner CREATEDB;",
    "SELECT 'CREATE DATABASE ${local.docs_directory_database} OWNER edms_owner' WHERE NOT EXISTS (SELECT 1 FROM pg_database WHERE datname = '${local.docs_directory_database}') \\gexec",
    "REVOKE CONNECT, TEMPORARY ON DATABASE ${local.docs_directory_database} FROM PUBLIC;",
    "GRANT CONNECT ON DATABASE ${local.docs_directory_database} TO edms_owner, edms_app, edms_backup;",
  ] : []
}

# --- docs-cloud-setup (long-running, one task) ---------------------------------------------------
#
# The API image with the API's own configuration (provisioning runs the API's real services) plus
# the owner's migration URL from the docs-migrate bundle, at the same pin docs-migrate uses. Queue
# consumers off: it serves no requests and processes no jobs. A Redis sidecar like docs-provision,
# because the application context it provisions through connects to Redis. Its own task role with
# the API's bucket rights (provisioning writes the tenant's first objects).

module "docs_cloud_setup" {
  source = "../modules/service"
  count  = local.docs_defined && local.cloud_setup_on ? 1 : 0

  prefix                     = local.common.prefix
  region                     = local.common.region
  account_id                 = var.account_id
  cluster_arn                = local.common.cluster_arn
  vpc_id                     = local.common.vpc_id
  subnet_ids                 = local.common.subnet_ids
  database_security_group_id = local.common.database_security_group_id
  secrets_kms_key_arn        = local.common.secrets_kms_key_arn
  log_retention_days         = local.common.log_retention_days

  name    = "docs-cloud-setup"
  image   = var.images.docs_api
  cpu     = 512
  memory  = 2048
  command = ["node", "apps/api/dist/cloud-setup.js"]

  environment = merge(local.docs_api_environment, {
    DOCS_CLOUD_SETUP        = "enabled"
    QUEUE_CONSUMERS_ENABLED = "false"
  })
  secret_arn        = aws_secretsmanager_secret.service["docs-api"].arn
  secret_keys       = [for k in local.docs_app_keys : k if k != "REDIS_PASSWORD" && !(k == "CONTROL_PLANE_TOKEN" && local.docs_token_delivered)]
  secret_version_id = lookup(var.secret_version_ids, "docs-api", "")
  extra_secrets = concat(
    local.docs_token_delivered ? [local.control_token_secret["docs-api"]] : [],
    [for e in local.docs_munaxa_secret : merge(e, { name = "MUNAXA_SIGN_IN_CLIENT_SECRETS" })],
    local.docs_cloud_secrets,
    [{
      name       = "DATABASE_MIGRATION_URL"
      secret_arn = aws_secretsmanager_secret.service["docs-migrate"].arn
      key        = "DATABASE_MIGRATION_URL"
      version_id = lookup(var.secret_version_ids, "docs-migrate", "")
    }],
  )

  sidecars = [merge(local.docs_redis_container, {
    logConfiguration = {
      logDriver = "awslogs"
      options = {
        awslogs-group         = "/munaxa/${var.environment}/docs-cloud-setup"
        awslogs-region        = var.region
        awslogs-stream-prefix = "redis"
      }
    }
  })]
  depends_on_sidecars = ["redis"]

  task_role_policy_json = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "DocumentObjects"
        Effect = "Allow"
        # DeleteObjectVersion: a cancelled cloud customer's files, every stored version, once
        # Control's 90 days are up (munaxa-docs#211 DocsCloudDeletion).
        Action   = ["s3:GetObject", "s3:PutObject", "s3:DeleteObject", "s3:DeleteObjectVersion", "s3:AbortMultipartUpload"]
        Resource = ["${local.docs_bucket.arn}/*"]
      },
      {
        Sid      = "DocumentBucketListing"
        Effect   = "Allow"
        Action   = ["s3:ListBucket", "s3:ListBucketVersions"]
        Resource = [local.docs_bucket.arn]
      },
    ]
  })

  create_service   = local.running
  desired_count    = lookup(var.desired_counts, "docs-cloud-setup", 1)
  connect_database = true
}
