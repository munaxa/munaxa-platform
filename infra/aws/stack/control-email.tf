# Munaxa Control's own email (munaxa-control#37, owner decision 20 Dec 2026): the reminders a
# cancelled cloud customer gets 30 and 7 days before their data is deleted. Through Resend, like
# Identity's and Docs' email.
#
#   null (default)  nothing: CONTROL_EMAIL_TRANSPORT stays "none" (Control logs that a reminder
#                   was due, and the deletion date still holds), and the control-api bundle contract
#                   is unchanged. The task definition is exactly as before.
#   set             the control-api bundle gains CONTROL_EMAIL_RESEND_API_KEY (a secret reference,
#                   never a value), and the plain environment switches the transport on.
#
# Set it only in the reviewed PR that pins a Control image containing munaxa-control#37 (older
# images do not know these settings and ignore them), after the key has been written into
# <env>/control-api and secret_version_ids.control-api names the version that holds it (ECS refuses
# to start a task whose secret names a JSON key the version lacks).

variable "control_email_config" {
  description = "Munaxa Control's reminder email through Resend: the sender (an address on a domain verified in Resend) and optional display name. The API key is CONTROL_EMAIL_RESEND_API_KEY in the <env>/control-api bundle, never here. Null keeps Control's email off and the task definition unchanged."
  type = object({
    from_address = string
    from_name    = optional(string, "Munaxa")
  })
  default = null

  validation {
    condition     = var.control_email_config == null || can(regex("^[a-z0-9._+-]+@([a-z0-9]([a-z0-9-]*[a-z0-9])?\\.)+[a-z]{2,}$", var.control_email_config.from_address))
    error_message = "control_email_config.from_address is one lower-case email address."
  }

  # Control's own rule (CONTROL_EMAIL_FROM_NAME): no quotes, angle brackets, backslash or line breaks.
  validation {
    condition     = var.control_email_config == null || can(regex("^[\\x20\\x21\\x23-\\x3b\\x3d\\x3f-\\x5b\\x5d-\\x7e]{1,64}$", var.control_email_config.from_name))
    error_message = "control_email_config.from_name is 1-64 printable ASCII characters without quotes, angle brackets or backslashes."
  }
}

locals {
  control_email = var.control_email_config != null

  control_email_environment = local.control_email ? {
    CONTROL_EMAIL_TRANSPORT = "resend"
    CONTROL_EMAIL_FROM      = var.control_email_config.from_address
    CONTROL_EMAIL_FROM_NAME = var.control_email_config.from_name
  } : {}

  control_email_secret_keys = local.control_email ? ["CONTROL_EMAIL_RESEND_API_KEY"] : []
}
