# Passkeys (munaxa-identity ADR-0018, owner 14 Dec 2026: "Ok build that", "Yes, all four rules";
# report docs/aws-migration/agent-reports/2026-12-14-munaxa-passkeys).
#
#   identity_passkeys = false  (default)  IDENTITY_PASSKEYS unset: Identity's passkey routes answer
#                                         404 and no page shows a passkey button.
#   identity_passkeys = true               IDENTITY_PASSKEYS=enabled, with:
#     IDENTITY_PASSKEY_ANDROID_APPS  the Work Android app (com.munaxa.work), its signing keys from
#                                    work_mobile_android_sha256, bound to the work-mobile client, so
#                                    the app may use passkeys on its own screen (Credential Manager)
#                                    and Identity publishes https://<identity host>/.well-known/assetlinks.json.
#     IDENTITY_PASSKEY_WEB_ORIGINS   the Work and operator hosts, which serve Identity's own pages
#                                    under their names (the edge), published as WebAuthn related
#                                    origins at https://<identity host>/.well-known/webauthn.
#
# The relying party id stays Identity's host (Identity's default): a passkey is bound to it for ever.
# In Testing the Work app's key is the public Testing key, so any APK signed with it could ask for a
# Testing passkey; Testing holds test people only, and work_mobile_android_sha256 refuses that key
# outside Testing.
variable "identity_passkeys" {
  description = "Turn on passkeys in Identity (munaxa-identity ADR-0018): IDENTITY_PASSKEYS=enabled, the Work Android app's keys and the Work and operator hosts as related origins."
  type        = bool
  default     = false
}

locals {
  identity_passkey_web_origins = compact([lookup(local.https, "work", ""), lookup(local.https, "operator", "")])

  identity_passkey_environment = !var.identity_passkeys ? {} : merge(
    { IDENTITY_PASSKEYS = "enabled" },
    length(var.work_mobile_android_sha256) == 0 ? {} : {
      IDENTITY_PASSKEY_ANDROID_APPS = "com.munaxa.work|${join(",", var.work_mobile_android_sha256)}|work-mobile"
    },
    length(local.identity_passkey_web_origins) == 0 ? {} : {
      IDENTITY_PASSKEY_WEB_ORIGINS = join(",", local.identity_passkey_web_origins)
    },
  )
}
