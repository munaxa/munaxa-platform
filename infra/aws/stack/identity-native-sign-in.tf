# Sign-in for Munaxa's own native apps (munaxa-identity docs/runbooks/native-sign-in.md; RFC 8252
# with PKCE, no client secret). Off by default: with identity_native_sign_in = "disabled" every
# native route answers 404 and nothing is added to the identity task. Owner steps, when the mobile
# app is ready: list its client id and exact redirect URIs in identity_native_clients, set
# identity_native_sign_in = "enabled" for that environment, apply, and roll Identity.

variable "identity_native_sign_in" {
  description = "Identity's native app sign-in (IDENTITY_NATIVE_SIGN_IN): disabled (default) or enabled. Needs identity_security_config (the hardened Identity image) and at least one client in identity_native_clients."
  type        = string
  default     = "disabled"

  validation {
    condition     = contains(["enabled", "disabled"], var.identity_native_sign_in)
    error_message = "identity_native_sign_in is enabled or disabled."
  }

  validation {
    condition     = var.identity_native_sign_in == "disabled" || var.identity_security_config != null
    error_message = "identity_native_sign_in = enabled needs identity_security_config (the hardened Identity image)."
  }

  validation {
    condition     = var.identity_native_sign_in == "disabled" || length(var.identity_native_clients) > 0
    error_message = "identity_native_sign_in = enabled needs at least one client in identity_native_clients."
  }
}

variable "identity_native_clients" {
  description = "Native app clients (IDENTITY_NATIVE_CLIENTS): each a client id and its exact redirect URIs: claimed https links (App Links / Universal Links) only, as Identity requires in production (security review 02, S2-9). No secrets: a native app cannot keep one."
  type = list(object({
    id            = string
    redirect_uris = list(string)
  }))
  default = []

  validation {
    condition     = alltrue([for client in var.identity_native_clients : can(regex("^[a-z0-9][a-z0-9-]{1,62}[a-z0-9]$", client.id)) && length(client.redirect_uris) > 0])
    error_message = "identity_native_clients: each id is 3 to 64 of a-z, 0-9 and -, with at least one redirect URI."
  }

  # Identity checks each URI again at start; here only what would break the variable's format.
  validation {
    condition     = alltrue(flatten([for client in var.identity_native_clients : [for uri in client.redirect_uris : can(regex("^https://[^\\s#;|]+$", uri))]]))
    error_message = "identity_native_clients: every redirect URI is a claimed https:// link, with no spaces, '#', ';' or '|'. A private-use scheme (com.munaxa.work:/path) is refused: any app on the device can register one."
  }
}

locals {
  # Only with the hardened image, whose configuration knows these names; disabled adds nothing.
  identity_native_environment = var.identity_security_config == null || var.identity_native_sign_in == "disabled" ? {} : {
    IDENTITY_NATIVE_SIGN_IN = "enabled"
    IDENTITY_NATIVE_CLIENTS = join(";", [for client in var.identity_native_clients : "${client.id}|${join(" ", client.redirect_uris)}"])
  }
}
