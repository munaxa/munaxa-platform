# The environment's data layer: one KMS key for data at rest, one PostgreSQL 16 instance shared
# by Identity, Control, Work and School (shared AWS hosting ADR §1), and one secret bundle per
# service.
#
# **Shared instance, separate everything else.** Each service has its own database, owner role and
# runtime role, created by the db-admin task (ops.tf, docs/runbooks in README.md) as the RDS master
# user. A service's runtime role cannot connect to another service's database
# (`REVOKE CONNECT ... FROM PUBLIC`), and each service's credentials are only in its own bundle,
# which only its execution role can read.
#
# **No values in Terraform.** The bundles are containers. Values are written by the operator from
# the console or CloudShell as new secret versions, then pinned with secret_version_ids. The RDS
# master password is managed by RDS in Secrets Manager and read by the db-admin task only.

resource "aws_kms_key" "data" {
  description             = "${local.prefix} data at rest: RDS, Secrets Manager bundles, logs"
  enable_key_rotation     = true
  deletion_window_in_days = 30

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = concat([
      {
        Sid       = "AccountAdministration"
        Effect    = "Allow"
        Principal = { AWS = "arn:aws:iam::${var.account_id}:root" }
        Action    = "kms:*"
        Resource  = "*"
      },
      {
        Sid       = "CloudWatchLogs"
        Effect    = "Allow"
        Principal = { Service = "logs.${var.region}.amazonaws.com" }
        Action    = ["kms:Encrypt", "kms:Decrypt", "kms:ReEncrypt*", "kms:GenerateDataKey*", "kms:Describe*"]
        Resource  = "*"
        Condition = {
          ArnLike = { "kms:EncryptionContext:aws:logs:arn" = "arn:aws:logs:${var.region}:${var.account_id}:log-group:/munaxa/${var.environment}/*" }
        }
      },
      ],
      # Only with the Identity cache (identity-cache.tf): its alarms publish to the ops topic, which
      # this key encrypts, so CloudWatch must be able to use the key for that topic. Testing never
      # has the cache, so its key policy is unchanged.
      var.identity_cache == null ? [] : [{
        Sid       = "CloudWatchAlarmsToOpsTopic"
        Effect    = "Allow"
        Principal = { Service = "cloudwatch.amazonaws.com" }
        Action    = ["kms:Decrypt", "kms:GenerateDataKey*"]
        Resource  = "*"
        # Only the account condition: whether CloudWatch's KMS request carries the alarm as
        # aws:SourceArn is not verified, and a condition it fails would silently drop every alarm.
        Condition = {
          StringEquals = { "aws:SourceAccount" = var.account_id }
        }
    }])
  })
}

resource "aws_kms_alias" "data" {
  name          = "alias/${local.prefix}-data"
  target_key_id = aws_kms_key.data.key_id
}

# --- PostgreSQL ----------------------------------------------------------------------------------

resource "aws_security_group" "database" {
  name        = "${local.prefix}-database"
  description = "Shared PostgreSQL: admits the tasks of each service and the db-admin task on 5432, nothing else"
  vpc_id      = aws_vpc.main.id
  tags        = { Name = "${local.prefix}-database" }
}

resource "aws_db_subnet_group" "main" {
  name       = local.prefix
  subnet_ids = [for s in aws_subnet.db : s.id]
}

resource "aws_db_parameter_group" "main" {
  name   = "${local.prefix}-pg16"
  family = "postgres16"

  # rds.force_ssl = 1 is also the postgres16 default, so RDS stores it with Source "system" and
  # reports ApplyMethod "pending-reboot" for it. The provider keeps it in state (it is configured)
  # with the ApplyMethod AWS returns and hashes apply_method into the set, so it must be declared
  # "pending-reboot" here, or every plan shows a `parameter` update (G3 recovery runs 42225271265
  # and 42227734534, 6 Nov 2026). The value is 1 either way; dropping the block (platform#56) only
  # turned the diff into a reset of the parameter.
  parameter {
    name         = "rds.force_ssl"
    value        = "1"
    apply_method = "pending-reboot"
  }

  parameter {
    name  = "log_min_duration_statement"
    value = "1000"
  }
}

resource "aws_db_instance" "main" {
  identifier     = "${local.prefix}-pg"
  engine         = "postgres"
  engine_version = "16"
  instance_class = var.database_instance_class

  allocated_storage = var.database_allocated_storage
  storage_type      = "gp3"
  storage_encrypted = true
  kms_key_id        = aws_kms_key.data.arn

  db_name                       = "postgres"
  username                      = "munaxa_admin"
  manage_master_user_password   = true
  master_user_secret_kms_key_id = aws_kms_key.data.arn

  db_subnet_group_name   = aws_db_subnet_group.main.name
  vpc_security_group_ids = [aws_security_group.database.id]
  parameter_group_name   = aws_db_parameter_group.main.name
  publicly_accessible    = false
  multi_az               = false

  backup_retention_period    = var.database_backup_retention_days
  backup_window              = "01:00-02:00"
  maintenance_window         = "sun:02:30-sun:03:30"
  copy_tags_to_snapshot      = true
  deletion_protection        = var.database_deletion_protection
  skip_final_snapshot        = false
  final_snapshot_identifier  = "${local.prefix}-pg-final"
  auto_minor_version_upgrade = true
  apply_immediately          = false

  performance_insights_enabled = false

  # Testing stops the instance between sessions (session workflow); a stopped instance is not drift.
  lifecycle {
    ignore_changes = [engine_version]
  }
}

# --- Secret bundles ------------------------------------------------------------------------------
#
# | Bundle                         | Keys (JSON)                                                        |
# | ------------------------------ | ------------------------------------------------------------------ |
# One bundle per service and one per migration job, so a running API never holds the credentials
# of its database's owner role. The db-admin task reads the URLs (not the other keys) to create the
# roles with those passwords.
#
# | Bundle                   | Keys (JSON)                                                         |
# | ------------------------ | ------------------------------------------------------------------- |
# | <env>/identity           | DATABASE_URL, IDENTITY_SIGNING_PRIVATE_KEY, IDENTITY_SIGNING_SECRET, |
# |                          | REDIS_URL, REDIS_PASSWORD (Testing: redis://:<pw>@127.0.0.1:6379,   |
# |                          | the sidecar's password; production: rediss://:<token>@<cache        |
# |                          | primary endpoint>:6379, the cache's AUTH token, identity-cache.tf)  |
# |                          | + MFA_ENCRYPTION_KEYS (only with identity_security_config, AW-01)   |
# |                          | + IDENTITY_SSO_MICROSOFT_CLIENT_SECRET, IDENTITY_SSO_GOOGLE_CLIENT_  |
# |                          |   SECRET (each only for a provider in identity_sso_config)          |
# |                          | + IDENTITY_EMAIL_RESEND_API_KEY (only with identity_email_config)   |
# |                          | + IDENTITY_PRODUCT_CREDENTIAL_WORK (identity_organisation_api)      |
# | <env>/identity-oidc-     | IDENTITY_OIDC_CLIENT_SECRETS (only with identity_oidc_clients): its  |
# |   clients                | own secret, so adding a relying party never rewrites the identity   |
# |                          | bundle (whose values nobody may read back to copy them)             |
# | <env>/control-api        | DATABASE_URL                                                        |
# |                          | + CONTROL_EMAIL_RESEND_API_KEY (only with control_email_config)     |
# | <env>/work-api           | DATABASE_URL, PII_MATCH_SECRET, CONTROL_PLANE_TOKEN                 |
# |                          | + IDENTITY_PRODUCT_CREDENTIAL (identity_organisation_api = enabled) |
# | <env>/school-api         | DATABASE_URL, JWT_ACCESS_SECRET, JWT_REFRESH_SECRET,                |
# |                          | CONTROL_PLANE_TOKEN, RESEND_API_KEY                                 |
# |                          | + IDENTITY_SIGN_IN_CLIENT_SECRETS (only with school_identity_sign_in)|
# | <env>/<product>-migrate  | DATABASE_MIGRATION_URL (the owner role)                             |
# | <env>/docs-api           | docs.tf local.docs_app_keys (only with hosts.docs)                  |
# | <env>/docs-operator      | EDMS_APP_PASSWORD, EDMS_BACKUP_PASSWORD (only with hosts.docs)      |
# | <env>/docs-migrate       | DATABASE_MIGRATION_URL, edms_owner on the tenant database: the one  |
# |                          | copy of the owner credential (only with hosts.docs; DC-01, L-5)     |

locals {
  # Identity's bundle. MFA_ENCRYPTION_KEYS is the hardened image's dedicated key ring (Identity
  # packages/config: `kid=base64key[,kid=base64key...]`, 32 random bytes each, never the signing key
  # or IDENTITY_SIGNING_SECRET). It is referenced only when identity_security_config is set: release
  # 5277d71 does not read it, and ECS refuses to start a task whose secret names a JSON key the
  # bundle version does not hold, so referencing it early would break that release.
  identity_secret_keys = concat(
    ["DATABASE_URL", "IDENTITY_SIGNING_PRIVATE_KEY", "IDENTITY_SIGNING_SECRET", "REDIS_URL", "REDIS_PASSWORD"],
    var.identity_security_config == null ? [] : ["MFA_ENCRYPTION_KEYS"],
    # Company sign-in client secrets (identity_sso_config): one key per configured provider only.
    try(var.identity_sso_config.microsoft_client_id, "") == "" ? [] : ["IDENTITY_SSO_MICROSOFT_CLIENT_SECRET"],
    try(var.identity_sso_config.google_client_id, "") == "" ? [] : ["IDENTITY_SSO_GOOGLE_CLIENT_SECRET"],
    # Password-reset email through Resend (identity_email_config, identity-email.tf).
    local.identity_email_secret_keys,
    # Work's product credential for the organisation role API (work-grant-transport.tf).
    local.identity_product_credential_keys,
  )

  secret_keys = merge(local.docs_enabled ? {
    docs-api      = local.docs_app_keys      # docs.tf; the Docs API and docs-provision
    docs-operator = local.docs_operator_keys # docs-db-admin only, never the API
    # docs-migrate and docs-db-admin only (DC-01, L-5). It follows hosts.docs like the other Docs
    # bundles, not the Docs images: it holds the owner credential, so pinning or clearing an image
    # must never schedule it for deletion (and a re-pin within the 30-day recovery window could not
    # recreate it). The owner writes its one value before the first docs-db-admin run.
    docs-migrate = local.docs_migrate_keys
    } : {}, {
    identity         = local.identity_secret_keys
    control-api      = concat(["DATABASE_URL"], local.control_email_secret_keys) # control-email.tf
    identity-migrate = ["DATABASE_MIGRATION_URL"]
    control-migrate  = ["DATABASE_MIGRATION_URL"]
    work-migrate     = ["DATABASE_MIGRATION_URL"]
    school-migrate   = ["DATABASE_MIGRATION_URL"]
    work-api         = concat(["DATABASE_URL", "PII_MATCH_SECRET", "CONTROL_PLANE_TOKEN"], local.work_product_credential_keys, local.work_push_secret_keys)
    school-api = concat(
      ["DATABASE_URL", "JWT_ACCESS_SECRET", "JWT_REFRESH_SECRET", "CONTROL_PLANE_TOKEN", "RESEND_API_KEY"],
      # Sign in with Munaxa Identity (school_identity_sign_in): `client-id=<secret>,...`.
      length(var.school_identity_sign_in) == 0 ? [] : ["IDENTITY_SIGN_IN_CLIENT_SECRETS"],
      local.school_push_secret_keys, # school-push.tf
    )
  })
}

resource "aws_secretsmanager_secret" "service" {
  for_each = local.secret_keys

  name                    = "${local.prefix}/${each.key}"
  description             = "${each.key} bundle; keys listed in infra/aws/stack/data.tf. Values are written by the operator, never by Terraform"
  kms_key_id              = aws_kms_key.data.arn
  recovery_window_in_days = 30
}

# Identity as an OIDC provider (identity_oidc_clients): the relying parties' client secrets,
# `client_id=<secret>,...`, read by the Identity task as IDENTITY_OIDC_CLIENT_SECRETS from their own
# secret <env>/identity-oidc-clients, never from an identity bundle key: a new bundle version must
# carry every existing value, and no operator or Claude session may read them back. Each relying
# party holds the same secret in its own bundle (School: school-api IDENTITY_SIGN_IN_CLIENT_SECRETS),
# so the operator creates this secret and writes that bundle in one step, inside AWS, before the
# apply that pins both (like <env>/identity-operator, it is not a Terraform resource: Terraform
# could only create it empty, after the bundle version it must match). Terraform reads its metadata
# only (DescribeSecret, never the value) for the full ARN, so the reference and the execution role's
# grant name exactly that secret; a plan fails if the operator has not created it. Rotate both together.
data "aws_secretsmanager_secret" "identity_oidc_clients" {
  count = length(var.identity_oidc_clients) == 0 ? 0 : 1
  name  = "${local.prefix}/identity-oidc-clients"
}

# Docs signs in with Munaxa by configuration (docs_munaxa_sign_in). The Docs client's secret has its
# own secret, so adding it never needs School's value in <env>/identity-oidc-clients to be read or
# regenerated: JSON key CLIENT_SECRETS, value "<client_id>=<secret>", written inside AWS before the
# apply that pins it (like identity-oidc-clients, not a Terraform resource; Terraform reads its
# metadata only). Identity reads it as IDENTITY_OIDC_CLIENT_SECRETS_EXTRA, docs-api as
# MUNAXA_SIGN_IN_CLIENT_SECRETS. Rotate by writing a new version and re-pinning both services.
data "aws_secretsmanager_secret" "identity_oidc_client_docs" {
  count = var.docs_munaxa_sign_in == null ? 0 : 1
  name  = "${local.prefix}/identity-oidc-client-docs"
}

# Docs Company email (docs_company_mail): the sealing key for saved company passwords and the
# Microsoft client secret, in their own secret <env>/docs-company-mail (JSON keys SEALING_KEY and
# MICROSOFT_CLIENT_SECRET), written inside AWS by docs-testing-secrets.sh company-mail before the
# apply that turns it on. Not a Terraform resource (Terraform could only create it empty); metadata
# only is read here, never the value; a plan fails if the owner has not created it.
data "aws_secretsmanager_secret" "docs_company_mail" {
  count = var.docs_company_mail == null ? 0 : 1
  name  = "${local.prefix}/docs-company-mail"
}

locals {
  docs_company_mail_secrets = var.docs_company_mail == null ? [] : concat([{
    name       = "MAIL_SETTINGS_SEALING_KEY"
    secret_arn = data.aws_secretsmanager_secret.docs_company_mail[0].arn
    key        = "SEALING_KEY"
    version_id = lookup(var.secret_version_ids, "docs-company-mail", "")
    }], var.docs_company_mail.microsoft_client_id == null ? [] : [{
    name       = "MAIL_OAUTH_MICROSOFT_CLIENT_SECRET"
    secret_arn = data.aws_secretsmanager_secret.docs_company_mail[0].arn
    key        = "MICROSOFT_CLIENT_SECRET"
    version_id = lookup(var.secret_version_ids, "docs-company-mail", "")
  }])
  docs_company_mail_environment = try(var.docs_company_mail.microsoft_client_id, null) == null ? {} : {
    MAIL_OAUTH_MICROSOFT_CLIENT_ID = var.docs_company_mail.microsoft_client_id
  }
}

locals {
  docs_munaxa_secret = var.docs_munaxa_sign_in == null ? [] : [{
    secret_arn = data.aws_secretsmanager_secret.identity_oidc_client_docs[0].arn
    key        = "CLIENT_SECRETS"
    version_id = lookup(var.secret_version_ids, "identity-oidc-client-docs", "")
  }]
}
