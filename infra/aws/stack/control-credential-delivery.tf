# --- Licence credentials delivered by Control (control_credential_delivery) ----------------------
#
# Without this, the owner issues a product's Control credential in the portal, copies it, and stores
# it in the product's bundle with an owner script (scripts/aws/owner/*-testing-secrets.sh
# replace-key CONTROL_PLANE_TOKEN), then a re-pin apply follows. Copying lost the token's last
# character twice (24 Nov 2026).
#
# With it, each listed product API gets one small secret of its own, <env>/<service>-control-token,
# holding {"CONTROL_PLANE_TOKEN": "mxc_..."}. When the owner clicks "Issue credential" for that
# product's deployment, Control writes the new credential into it (munaxa-control
# catalogue/credential-delivery.ts) and shows nobody the token. The service reads the secret's
# current version, unpinned, at every task start, so no re-pin and no apply follow an issue.
#
# | Who            | May                                                                          |
# |----------------|------------------------------------------------------------------------------|
# | control-api    | secretsmanager:PutSecretValue on exactly these secrets, and kms:GenerateDataKey |
# |   task role    | through Secrets Manager with these secrets' ARNs as encryption context. No   |
# |                | GetSecretValue, no kms:Decrypt: it can write a token but never read one back,|
# |                | and it can write nothing else (the bundles, with the database URLs, are out  |
# |                | of reach).                                                                   |
# | <service>      | GetSecretValue on its own token secret only (execution role), as on its bundle |
# |   execution    |                                                                              |
#
# Both are also capped by the workload boundary (bootstrap/iam.tf ControlTokenDelivery*), which
# admits PutSecretValue only on munaxa-<env>/*-control-token secrets.
#
# Terraform creates the secrets empty: values are never Terraform's (data.tf). A service whose
# secret has no version cannot start, so before the first start after the apply that lists it, the
# secret needs a first version: the owner issues the credential in the Control portal while Control
# runs, or the marked placeholder pending-control-credential-<hex> is written once (the same
# placeholder the bundles carried) and the issue follows. Rotating: issue a new credential (the
# service picks it up at its next start), then revoke the old one once the service has restarted.

locals {
  control_token_product = { docs-api = "docs", work-api = "work", school-api = "school" }

  # The secrets exist only for services listed AND defined in this environment, and only while
  # Control is: nothing else would ever write them.
  control_token_service_defined = {
    docs-api   = local.docs_defined
    work-api   = local.defined.work_api
    school-api = local.defined.school_api
  }
  control_token_services = local.defined.control_api ? {
    for service, deployment in var.control_credential_delivery : service => deployment
    if local.control_token_service_defined[service]
  } : {}

  # The extra secret each listed service reads its token from (modules/service extra_secrets).
  control_token_secret = {
    for service, _ in local.control_token_services : service => {
      name       = "CONTROL_PLANE_TOKEN"
      secret_arn = aws_secretsmanager_secret.control_token[service].arn
      key        = "CONTROL_PLANE_TOKEN"
      version_id = "" # the current version: a new credential needs no re-pin
    }
  }

  # Control's view (CONTROL_CREDENTIAL_DELIVERY): deployment name, product, full secret ARN.
  control_credential_delivery_environment = length(local.control_token_services) == 0 ? {} : {
    CONTROL_CREDENTIAL_DELIVERY = jsonencode([
      for service, deployment in local.control_token_services : {
        deployment = deployment
        product    = local.control_token_product[service]
        secretArn  = aws_secretsmanager_secret.control_token[service].arn
      }
    ])
  }

  control_token_arns = [for service, _ in local.control_token_services : aws_secretsmanager_secret.control_token[service].arn]

  control_credential_delivery_on = length(local.control_token_services) > 0
  control_credential_delivery_statements = concat(
    local.control_credential_delivery_on ? [{
      Sid      = "DeliverLicenceCredentials"
      Effect   = "Allow"
      Action   = ["secretsmanager:PutSecretValue"]
      Resource = local.control_token_arns
    }] : [],
    local.control_credential_delivery_on ? [{
      # Secrets Manager asks KMS for a data key to encrypt each new version, on Control's behalf.
      Sid      = "EncryptLicenceCredentials"
      Effect   = "Allow"
      Action   = ["kms:GenerateDataKey"]
      Resource = [aws_kms_key.data.arn]
      Condition = {
        StringEquals = {
          "kms:ViaService"                  = "secretsmanager.${var.region}.amazonaws.com"
          "kms:EncryptionContext:SecretARN" = local.control_token_arns
        }
      }
    }] : [],
  )
}

resource "aws_secretsmanager_secret" "control_token" {
  for_each = local.control_token_services

  name                    = "${local.prefix}/${each.key}-control-token"
  description             = "CONTROL_PLANE_TOKEN of ${each.key}, written by Control when the ${each.value} credential is issued (control-credential-delivery.tf). Never written by Terraform"
  kms_key_id              = aws_kms_key.data.arn
  recovery_window_in_days = 30
}
