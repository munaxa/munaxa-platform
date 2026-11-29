# Self-service password reset (report 2026-11-29-identity-self-service-password-reset; munaxa-identity
# #36, docs/runbooks/password-recovery.md). Identity mails the reset link through Amazon SES with its
# own task role. The SES identity and configuration set are bootstrap's (bootstrap/email.tf), and the
# workload boundary admits the send there (OwnEmail); this file adds only what uses them:
#
#   null (default)  nothing: no task role, and IDENTITY_PASSWORD_RESET stays "disabled"
#                   (services.tf). The task definition is exactly as before.
#   set             an Identity task role allowed ses:SendEmail on that identity and configuration
#                   set, from from_address only (ses:FromAddress), and the settings that switch
#                   recovery on: IDENTITY_PASSWORD_RESET=enabled, IDENTITY_EMAIL_TRANSPORT=ses, the
#                   sender, the region, the configuration set and the reset page URL on Identity's
#                   own origin (which CSRF_TRUSTED_ORIGINS already lists).
#
# Set it only in the reviewed PR that pins an Identity image containing munaxa-identity#36: older
# images do not know IDENTITY_EMAIL_TRANSPORT=ses and refuse to start. And only once the SES
# identity is verified (the owner's DKIM records) and the account is out of the SES sandbox, or
# every reset email to an unverified address is refused (the link is then revoked; people see the
# usual "check your email" notice and nothing arrives).

variable "identity_email_config" {
  description = "Self-service password reset for Identity: the SES sender (an address on the bootstrap email_domains entry for this environment), optional display name and the bootstrap configuration set. Null keeps password reset disabled and the task definition unchanged."
  type = object({
    from_address      = string
    from_name         = optional(string, "Munaxa")
    configuration_set = string
  })
  default = null

  validation {
    condition     = var.identity_email_config == null || can(regex("^[a-z0-9._+-]+@([a-z0-9]([a-z0-9-]*[a-z0-9])?\\.)+[a-z]{2,}$", var.identity_email_config.from_address))
    error_message = "identity_email_config.from_address is one lower-case email address."
  }

  # Identity's own rule (IDENTITY_EMAIL_FROM_NAME): printable ASCII, no quotes, brackets or backslash.
  validation {
    condition     = var.identity_email_config == null || can(regex("^[\\x20\\x21\\x23-\\x3b\\x3d\\x3f-\\x5b\\x5d-\\x7e]{1,64}$", var.identity_email_config.from_name))
    error_message = "identity_email_config.from_name is 1-64 printable ASCII characters without quotes, angle brackets or backslashes."
  }

  # bootstrap/email.tf names every configuration set munaxa-<env>-identity, and the boundary admits
  # only that one.
  validation {
    condition     = var.identity_email_config == null || can(regex("^munaxa-(nonprod|prod)-identity$", var.identity_email_config.configuration_set))
    error_message = "identity_email_config.configuration_set is the bootstrap one, munaxa-<env>-identity."
  }

  validation {
    condition     = var.identity_email_config == null || try(var.identity_email_config.configuration_set == "munaxa-${var.environment}-identity", false)
    error_message = "identity_email_config.configuration_set names another environment's configuration set; the workload boundary would refuse every send."
  }

  validation {
    condition     = var.identity_email_config == null || var.identity_security_config != null
    error_message = "identity_email_config needs identity_security_config: only the hardened Identity image (identity#7 onwards, and #36 for ses) can send reset email."
  }
}

locals {
  identity_email        = var.identity_email_config != null
  identity_email_domain = local.identity_email ? split("@", var.identity_email_config.from_address)[1] : ""

  identity_email_environment = local.identity_email ? {
    IDENTITY_PASSWORD_RESET              = "enabled"
    IDENTITY_PASSWORD_RESET_URL          = "${local.https.identity}/api/auth/password/reset"
    IDENTITY_EMAIL_TRANSPORT             = "ses"
    IDENTITY_EMAIL_FROM                  = var.identity_email_config.from_address
    IDENTITY_EMAIL_FROM_NAME             = var.identity_email_config.from_name
    IDENTITY_EMAIL_SES_REGION            = var.region
    IDENTITY_EMAIL_SES_CONFIGURATION_SET = var.identity_email_config.configuration_set
  } : {}

  identity_email_task_policy = local.identity_email ? jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Sid    = "SendPasswordResetEmail"
      Effect = "Allow"
      Action = "ses:SendEmail"
      Resource = [
        "arn:aws:ses:${var.region}:${var.account_id}:identity/${local.identity_email_domain}",
        "arn:aws:ses:${var.region}:${var.account_id}:configuration-set/${var.identity_email_config.configuration_set}",
      ]
      Condition = { StringEquals = { "ses:FromAddress" = var.identity_email_config.from_address } }
    }]
  }) : null
}
