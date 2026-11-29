# Self-service password reset (report 2026-11-29-identity-self-service-password-reset; munaxa-identity
# #36 and #37, docs/runbooks/password-recovery.md). Identity mails the reset link through Resend
# (owner decision 29 Nov 2026: Munaxa already sends Docs email through Resend, from the verified
# domain notify.munaxa.com).
#
#   null (default)  nothing: IDENTITY_PASSWORD_RESET stays "disabled" (services.tf) and the identity
#                   bundle contract is unchanged. The task definition is exactly as before.
#   set             the identity bundle gains IDENTITY_EMAIL_RESEND_API_KEY (a secret reference,
#                   never a value), and the plain environment switches recovery on:
#                   IDENTITY_PASSWORD_RESET=enabled, IDENTITY_EMAIL_TRANSPORT=resend, the sender and
#                   the reset page URL on Identity's own origin (which CSRF_TRUSTED_ORIGINS lists).
#
# Set it only in the reviewed PR that pins an Identity image containing munaxa-identity#37 (older
# images do not know `resend` and refuse to start), after the key has been written into
# <env>/identity and secret_version_ids.identity names the version that holds it (ECS refuses to
# start a task whose secret names a JSON key the version lacks).

variable "identity_email_config" {
  description = "Self-service password reset for Identity through Resend: the sender (an address on a domain verified in Resend) and optional display name. The API key is IDENTITY_EMAIL_RESEND_API_KEY in the <env>/identity bundle, never here. Null keeps password reset disabled and the task definition unchanged."
  type = object({
    from_address = string
    from_name    = optional(string, "Munaxa")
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

  validation {
    condition     = var.identity_email_config == null || var.identity_security_config != null
    error_message = "identity_email_config needs identity_security_config: only the hardened Identity image (identity#7 onwards, and #37 for resend) can send reset email."
  }
}

locals {
  identity_email = var.identity_email_config != null

  identity_email_environment = local.identity_email ? {
    IDENTITY_PASSWORD_RESET     = "enabled"
    IDENTITY_PASSWORD_RESET_URL = "${local.https.identity}/api/auth/password/reset"
    IDENTITY_EMAIL_TRANSPORT    = "resend"
    IDENTITY_EMAIL_FROM         = var.identity_email_config.from_address
    IDENTITY_EMAIL_FROM_NAME    = var.identity_email_config.from_name
  } : {}

  identity_email_secret_keys = local.identity_email ? ["IDENTITY_EMAIL_RESEND_API_KEY"] : []
}
