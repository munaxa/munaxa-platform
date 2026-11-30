# Munaxa Work's grants by introspection, and the organisation role API (munaxa-identity ADR-0009,
# munaxa-work ADR-0081; security review of 29 Nov 2026, findings M-4 and M-6). Code only: nothing
# here creates a secret or writes a value.
#
# --- The rollout (M-6) --------------------------------------------------------------------------
#
# Identity stops putting Work grants in the token (IDENTITY_TOKEN_PRODUCT_GRANTS, default omit) and
# Work reads them from introspection, refusing token grants (PLATFORM_AUTH_TOKEN_GRANTS, default
# refuse). With both defaults, only one deploy order works. Stating both sides here makes every
# order work while the two images move:
#
#   Identity embed + Work accept   an old or new Work, against an old or new Identity, sees grants:
#                                  in the token when Identity puts them there, from introspection
#                                  when it answers them (which then wins).
#   then Identity omit             (a follow-up, once both new images run): the cookie stops
#                                  carrying Work grants; Work reads introspection.
#   then Work refuse               (the same follow-up or the next): token grants are ignored.
#
# During the embed window a person whose grants do not fit the browser's cookie is refused at sign-in
# with "ask your administrator to review your roles" (ADR-0009 H-2) rather than signed out silently;
# keep the window short. In production Work refuses `accept` without a last day, and after it.
#
# --- The organisation role API (M-4) -------------------------------------------------------------
#
# Identity's /api/auth/organisation/* takes an administrator's bearer token, and in production
# requires the product's own credential beside it (Identity refuses to start otherwise). Disabled
# here until the owner has created that credential:
#
#   1. Generate 32+ random characters (e.g. `openssl rand -base64 36`) in a shell that is not logged.
#   2. Write it as IDENTITY_PRODUCT_CREDENTIAL_WORK into a new version of <env>/identity, and as
#      IDENTITY_PRODUCT_CREDENTIAL into a new version of <env>/work-api, carrying every existing key
#      of each bundle unchanged.
#   3. Pin both new versions in secret_version_ids, set identity_organisation_api = "enabled", plan,
#      review, apply.
#
# Until then the Work administration screen answers role changes with
# work.role_administration_unavailable, and roles are changed with operator-cli (ADR-0006).

variable "work_grant_transport" {
  description = "How Work grants travel during the introspection rollout (munaxa-identity ADR-0009, munaxa-work ADR-0081). Null tells neither service, so each image's default applies (Identity omit, Work refuse)."
  type = object({
    identity_token_product_grants = string
    work_token_grants             = string
    # The last day Work may read token grants (YYYY-MM-DD). Required with work_token_grants = accept.
    work_token_grants_until = optional(string, "")
  })
  default = null

  validation {
    condition = var.work_grant_transport == null || (
      contains(["omit", "embed"], var.work_grant_transport.identity_token_product_grants) &&
      contains(["refuse", "accept"], var.work_grant_transport.work_token_grants)
    )
    error_message = "work_grant_transport is { identity_token_product_grants = omit|embed, work_token_grants = refuse|accept }."
  }

  # Work refuses `accept` in production without a last day (packages/config tokenGrantIssues there).
  validation {
    condition = var.work_grant_transport == null || (
      var.work_grant_transport.work_token_grants == "accept"
      ? can(regex("^[0-9]{4}-[0-9]{2}-[0-9]{2}$", var.work_grant_transport.work_token_grants_until))
      : var.work_grant_transport.work_token_grants_until == ""
    )
    error_message = "work_grant_transport.work_token_grants_until is a date (YYYY-MM-DD) with work_token_grants = accept, and empty otherwise."
  }

  # Omit with accept is the end state's first half; embed with refuse is the one pair that could
  # put grants in a token nobody reads while refusing them: harmless, but never intended.
  validation {
    condition     = var.work_grant_transport == null || !(var.work_grant_transport.identity_token_product_grants == "embed" && var.work_grant_transport.work_token_grants == "refuse")
    error_message = "work_grant_transport: embed is only for the rollout, with work_token_grants = accept."
  }
}

variable "identity_organisation_api" {
  description = "Identity's organisation role API (ADR-0009): disabled (default) until the owner has created Work's product credential in both bundles; enabled adds IDENTITY_PRODUCT_CREDENTIAL_WORK to the identity task and IDENTITY_PRODUCT_CREDENTIAL to the work-api task. See the owner steps at the top of work-grant-transport.tf."
  type        = string
  default     = "disabled"

  validation {
    condition     = contains(["enabled", "disabled"], var.identity_organisation_api)
    error_message = "identity_organisation_api is enabled or disabled."
  }

  # The hardened Identity image is the only one with the API, and it refuses to start in production
  # with the API enabled and no credential; the credential is a bundle key it reads only then.
  validation {
    condition     = var.identity_organisation_api == "disabled" || var.identity_security_config != null
    error_message = "identity_organisation_api = enabled needs identity_security_config (the hardened Identity image)."
  }
}

locals {
  # Identity: only with the hardened image (identity_security_config), whose configuration knows
  # these names; null leaves release 5277d71's environment exactly as it was.
  identity_work_grant_environment = var.identity_security_config == null ? {} : merge(
    { IDENTITY_ORGANISATION_API = var.identity_organisation_api },
    var.work_grant_transport == null ? {} : {
      IDENTITY_TOKEN_PRODUCT_GRANTS = var.work_grant_transport.identity_token_product_grants
    },
  )

  work_grant_environment = var.work_grant_transport == null ? {} : merge(
    { PLATFORM_AUTH_TOKEN_GRANTS = var.work_grant_transport.work_token_grants },
    var.work_grant_transport.work_token_grants_until == "" ? {} : {
      PLATFORM_AUTH_TOKEN_GRANTS_UNTIL = var.work_grant_transport.work_token_grants_until
    },
  )

  identity_product_credential_keys = var.identity_organisation_api == "enabled" ? ["IDENTITY_PRODUCT_CREDENTIAL_WORK"] : []
  work_product_credential_keys     = var.identity_organisation_api == "enabled" ? ["IDENTITY_PRODUCT_CREDENTIAL"] : []
}
