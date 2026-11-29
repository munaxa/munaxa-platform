# Self-service password reset (report 2026-11-29-identity-self-service-password-reset): the Amazon
# SES side of Identity's `ses` email transport (munaxa-identity#36, apps/api/src/delivery/email.ts).
#
# Here, not in stack/, because SES is account-wide and the workload boundary below has to admit the
# send anyway, and both are root-applied bootstrap concerns. stack/ creates only what uses them: the
# Identity task role (allowed ses:SendEmail from one address) and the task's settings.
#
# Per environment with a domain in var.email_domains:
#
#   configuration set  munaxa-<env>-identity: TLS required to the receiving server (a reset link is
#                      a credential), account-level suppression of bounced and complaining
#                      addresses, reputation metrics. Sending events are not exported.
#   domain identity    <domain> with Easy DKIM (RSA 2048). It verifies once the three CNAME records
#                      of output email_dns_records exist in Cloudflare (owner action, DNS only, not
#                      proxied). DNS is never changed here.
#   boundary statement ses:SendEmail on that identity and configuration set only (iam.tf,
#                      OwnEmail). The task role pins ses:FromAddress.
#
# Not here, done once per account: the SES production access request (the account starts in the
# sandbox, where it sends only to verified addresses). Report file 02 has the request.

variable "email_domains" {
  description = "Per stack environment, the domain Identity sends password-reset email from (an SES domain identity with DKIM). An environment without an entry gets no SES resource and no OwnEmail boundary statement."
  type        = map(string)
  default = {
    nonprod = "test.munaxa.com"
  }

  validation {
    condition     = alltrue([for k in keys(var.email_domains) : contains(["nonprod", "prod"], k)])
    error_message = "email_domains keys are nonprod and/or prod."
  }

  validation {
    condition     = alltrue([for d in values(var.email_domains) : can(regex("^([a-z0-9]([a-z0-9-]*[a-z0-9])?\\.)+[a-z]{2,}$", d)) && endswith(d, "munaxa.com")])
    error_message = "Each email domain is a lower-case domain name under munaxa.com."
  }

  validation {
    condition     = length(distinct(values(var.email_domains))) == length(var.email_domains)
    error_message = "Each environment sends from its own domain, so one environment's reputation never affects the other's."
  }
}

locals {
  email_configuration_set = { for env, _ in var.email_domains : env => "munaxa-${env}-identity" }
  # The workload boundary's OwnEmail statement (iam.tf), by environment; empty without a domain.
  email_send_statements = {
    for env in keys(var.deploy_environments) : env => contains(keys(var.email_domains), env) ? [{
      Sid    = "OwnEmail"
      Effect = "Allow"
      Action = "ses:SendEmail"
      Resource = [
        "arn:aws:ses:${var.region}:${var.account_id}:identity/${var.email_domains[env]}",
        "arn:aws:ses:${var.region}:${var.account_id}:configuration-set/${local.email_configuration_set[env]}",
      ]
    }] : []
  }
}

resource "aws_sesv2_configuration_set" "identity" {
  for_each = var.email_domains

  configuration_set_name = local.email_configuration_set[each.key]

  delivery_options {
    tls_policy = "REQUIRE"
  }

  reputation_options {
    reputation_metrics_enabled = true
  }

  sending_options {
    sending_enabled = true
  }

  suppression_options {
    suppressed_reasons = ["BOUNCE", "COMPLAINT"]
  }

  tags = { Environment = each.key }
}

resource "aws_sesv2_email_identity" "identity" {
  for_each = var.email_domains

  email_identity         = each.value
  configuration_set_name = aws_sesv2_configuration_set.identity[each.key].configuration_set_name

  dkim_signing_attributes {
    next_signing_key_length = "RSA_2048_BIT"
  }

  tags = { Environment = each.key }
}

output "email_dns_records" {
  description = "Per environment, the DKIM CNAME records the owner adds in Cloudflare (DNS only, not proxied). The SES identity verifies by itself once they resolve."
  value = {
    for env, identity in aws_sesv2_email_identity.identity : env => [
      for token in try(identity.dkim_signing_attributes[0].tokens, []) : {
        type    = "CNAME"
        name    = "${token}._domainkey.${identity.email_identity}"
        content = "${token}.dkim.amazonses.com"
        proxied = false
      }
    ]
  }
}

output "email_identity_settings" {
  description = "Per environment, what stack/ identity_email_config must name: the sending domain and the configuration set."
  value = {
    for env, domain in var.email_domains : env => {
      domain            = domain
      configuration_set = local.email_configuration_set[env]
    }
  }
}
