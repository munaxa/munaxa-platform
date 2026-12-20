# Deleting a cancelled cloud customer's Work data once Munaxa Control's 90 days run out (owner
# decision 20 Dec 2026; munaxa-control#37, munaxa-work#189), in a task of its own (security review
# 20 Dec, M-2): never in the internet-facing API.
#
# | Piece              | What it gets                                                               |
# | ------------------ | -------------------------------------------------------------------------- |
# | work-cloud-deletion | one long-running task, the Work API image, `node dist/cloud-deletion.js`, |
# |                    | WORK_CLOUD_DELETION=enabled; no port, no load balancer, no discovery name  |
# | its database role  | the owner (work-migrate's DATABASE_MIGRATION_URL, as DATABASE_URL): only   |
# |                    | the owner may run app_close_tenant and app_purge_tenant (work_app may not, |
# |                    | review L-1). No new copy of a password anywhere, like docs-cloud-setup.    |
# | its task role      | the Work files bucket: list versions and erase objects and their versions  |
# |                    | under tenants/ only. work-api keeps PutObject and GetObject, nothing more. |
#
# Off unless work_data_deletion is true, which needs cloud_setup (Work's Identity client closes the
# company's organisation). Turn it on in the reviewed PR that pins a Work image containing
# munaxa-work#189. Control hands a deletion out only after the 7-day reminder was sent or the
# operator recorded telling the customer, so with Control's email off nothing is deleted.
#
# School's deletion task (munaxa-school#68, `node dist/deletion.js`, SCHOOL_DELETION=enabled) is not
# here: it needs School's New school settings (the deployment's Identity client), which this stack
# does not set yet, so cloud schools cannot be made or deleted in AWS. school-api has no version
# rights. Docs deletes from docs-cloud-setup (cloud-setup.tf), its own task already.

variable "work_data_deletion" {
  description = "Run the Work data deletion task (data-deletion.tf, munaxa-work#189): deletes a cancelled cloud company's data when Munaxa Control says its 90 days are up. Needs cloud_setup. False runs nothing."
  type        = bool
  default     = false

  validation {
    condition     = !var.work_data_deletion || var.cloud_setup != null
    error_message = "work_data_deletion needs cloud_setup: Work's own Identity client removes the company's organisation."
  }
}

locals {
  work_deletion_on = local.defined.work_api && local.cloud_setup_on && var.work_data_deletion
}

module "work_cloud_deletion" {
  source = "../modules/service"
  count  = local.work_deletion_on ? 1 : 0

  prefix                     = local.common.prefix
  region                     = local.common.region
  account_id                 = var.account_id
  cluster_arn                = local.common.cluster_arn
  vpc_id                     = local.common.vpc_id
  subnet_ids                 = local.common.subnet_ids
  database_security_group_id = local.common.database_security_group_id
  secrets_kms_key_arn        = local.common.secrets_kms_key_arn
  log_retention_days         = local.common.log_retention_days

  name    = "work-cloud-deletion"
  image   = var.images.work_api
  cpu     = 256
  memory  = 512
  command = ["node", "dist/cloud-deletion.js"]

  environment = {
    NODE_ENV                   = "production"
    PLATFORM_AUTH_ISSUER       = local.https.identity
    PLATFORM_AUTH_AUDIENCE     = "munaxa-work"
    PLATFORM_AUTH_ALGORITHM    = "ES256"
    PLATFORM_AUTH_PUBLIC_KEYS  = var.identity_public_keys
    LICENSING_MODE             = "CONTROL_PLANE"
    CONTROL_PLANE_URL          = local.https.control_api
    DOCUMENTS_STORAGE          = "s3"
    DOCUMENTS_S3_BUCKET        = local.work_files_bucket.bucket
    DOCUMENTS_S3_REGION        = var.region
    WORK_CLOUD_DELETION        = "enabled"
    WORK_CLOUD_SETUP_CLIENT_ID = var.cloud_setup.work_client_id
  }

  # The work-api bundle for what Work needs to start (PII_MATCH_SECRET, the Control token), never its
  # DATABASE_URL: the owner's URL takes its place.
  secret_arn = aws_secretsmanager_secret.service["work-api"].arn
  secret_keys = [
    for k in local.secret_keys["work-api"] : k
    if contains(["PII_MATCH_SECRET", "CONTROL_PLANE_TOKEN"], k) && !(k == "CONTROL_PLANE_TOKEN" && contains(keys(local.control_token_secret), "work-api"))
  ]
  secret_version_id = lookup(var.secret_version_ids, "work-api", "")
  extra_secrets = concat(
    contains(keys(local.control_token_secret), "work-api") ? [local.control_token_secret["work-api"]] : [],
    local.work_cloud_secrets,
    [{
      name       = "DATABASE_URL"
      secret_arn = aws_secretsmanager_secret.service["work-migrate"].arn
      key        = "DATABASE_MIGRATION_URL"
      version_id = lookup(var.secret_version_ids, "work-migrate", "")
    }],
  )

  task_role_policy_json = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid      = "EraseCancelledTenantDocuments"
        Effect   = "Allow"
        Action   = ["s3:DeleteObject", "s3:DeleteObjectVersion"]
        Resource = ["${local.work_files_bucket.arn}/tenants/*"]
      },
      {
        Sid       = "ListTenantDocumentVersions"
        Effect    = "Allow"
        Action    = ["s3:ListBucketVersions"]
        Resource  = [local.work_files_bucket.arn]
        Condition = { StringLike = { "s3:prefix" = ["tenants/*"] } }
      },
    ]
  })

  create_service   = local.running
  desired_count    = 1 # one copy: two would race each other over the same deletion (review I-2)
  connect_database = true
}
