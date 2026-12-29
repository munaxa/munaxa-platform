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
  description = "Native app clients (IDENTITY_NATIVE_CLIENTS): each a client id and its exact redirect URIs: claimed https links (App Links / Universal Links) only, as Identity requires in production (security review 02, S2-9). No secrets: a native app cannot keep one. exchange_clients: the identity_oidc_clients whose server may exchange this app's sign-in once for an id token (Identity ADR-0013; the School staff apps, whose API keeps its own session)."
  type = list(object({
    id               = string
    redirect_uris    = list(string)
    exchange_clients = optional(list(string), [])
  }))
  default = []

  validation {
    condition     = alltrue([for client in var.identity_native_clients : can(regex("^[a-z0-9][a-z0-9-]{1,62}[a-z0-9]$", client.id)) && length(client.redirect_uris) > 0])
    error_message = "identity_native_clients: each id is 3 to 64 of a-z, 0-9 and -, with at least one redirect URI."
  }

  # An exchange client is a configured confidential client (Identity refuses any other at start):
  # one of identity_oidc_clients, or School's cloud client (cloud_setup.school_client_id, which
  # cloud-setup.tf adds to Identity's clients for every cloud school's organisation).
  validation {
    condition = alltrue(flatten([
      for client in var.identity_native_clients : [
        for exchange in client.exchange_clients : contains(concat(
          [for oidc in var.identity_oidc_clients : oidc.client_id],
          try(var.cloud_setup.school_client_id, null) == null ? [] : [var.cloud_setup.school_client_id],
        ), exchange)
      ]
    ]))
    error_message = "identity_native_clients: every exchange client is a client_id in identity_oidc_clients."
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
    IDENTITY_NATIVE_CLIENTS = join(";", [
      for client in var.identity_native_clients :
      length(client.exchange_clients) == 0
      ? "${client.id}|${join(" ", client.redirect_uris)}"
      : "${client.id}|${join(" ", client.redirect_uris)}|${join(" ", client.exchange_clients)}"
    ])
  }
}

# The Munaxa Work Android app's signing keys, by SHA-256 certificate fingerprint (as keytool prints
# it). Work admin publishes them in /.well-known/assetlinks.json on the Work host, so Android opens
# the app, and only the app, for the sign-in return link https://<work host>/app/signed-in. Empty
# publishes nothing (404), and the browser keeps the return link instead.
variable "work_mobile_android_sha256" {
  description = "SHA-256 signing-certificate fingerprints of the Munaxa Work Android app, published in the Work host's assetlinks.json."
  type        = list(string)
  default     = []

  validation {
    condition     = alltrue([for fingerprint in var.work_mobile_android_sha256 : can(regex("^([0-9A-F]{2}:){31}[0-9A-F]{2}$", fingerprint))])
    error_message = "work_mobile_android_sha256: each entry is 32 upper-case hex pairs joined by ':'."
  }

  # The Testing key and its password are public (munaxa-work apps/mobile/android/testing-signing),
  # so anyone can sign an APK with it. Only Testing may ever vouch for it.
  validation {
    condition     = var.environment == "nonprod" || !contains(var.work_mobile_android_sha256, "27:90:29:2D:90:58:BF:C0:02:43:AA:E5:D5:5E:D2:43:26:61:C2:7E:71:4A:1E:B7:6B:A8:55:F7:FC:B0:3D:7F")
    error_message = "work_mobile_android_sha256: the public Testing signing key is for nonprod only."
  }
}

locals {
  work_mobile_environment = length(var.work_mobile_android_sha256) == 0 ? {} : {
    WORK_MOBILE_ANDROID_SHA256 = join(",", var.work_mobile_android_sha256)
  }
}
