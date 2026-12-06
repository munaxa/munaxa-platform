variable "account_id" {
  type    = string
  default = "229251310592"
}

variable "region" {
  type    = string
  default = "eu-central-1"
}

variable "github_owner" {
  type    = string
  default = "munaxa"
}

# The immutable GitHub identifiers (owner@id/name@id subjects), so a renamed or re-created
# repository or organisation of the same name can never match a trust policy.
variable "github_owner_id" {
  type    = string
  default = "311481412"
}

variable "github_repositories" {
  description = "Repository ids by name. munaxa-platform runs Terraform; the products publish images."
  type        = map(string)
  default = {
    munaxa-platform = "1318353961"
    munaxa-identity = "1354378376"
    munaxa-control  = "1434295290"
    munaxa-work     = "1318345640"
    munaxa-school   = "1318345275"
  }
}

variable "image_repositories" {
  description = "ECR repositories per product repository: munaxa-<product>/<image>."
  type        = map(list(string))
  default = {
    munaxa-identity = ["api", "migrate"]
    munaxa-control  = ["api", "migrate", "portal"]
    munaxa-work     = ["api", "admin", "migrate", "employee-portal", "manager-portal"]
    munaxa-school   = ["api", "admin", "migrate"]
  }
}

variable "testing_image_environment" {
  description = "The GitHub environment (in each product repository) whose jobs may assume that product's image publisher for Testing images: no reviewer, so the trust also requires refs/heads/main and publish-images-testing.yml."
  type        = string
  default     = "image-testing"

  validation {
    condition     = can(regex("^[A-Za-z0-9._-]+$", var.testing_image_environment)) && var.testing_image_environment != "image-release"
    error_message = "Use a single environment name, with no wildcard, other than image-release."
  }
}

variable "deploy_environments" {
  description = "Per stack environment, the GitHub environments of munaxa-platform whose main-branch jobs may run its Terraform (one CI role and one deployer each, R-17)."
  type        = map(list(string))
  default = {
    nonprod = ["aws-nonprod"]
    prod    = ["aws-prod"]
  }

  validation {
    condition     = toset(keys(var.deploy_environments)) == toset(["nonprod", "prod"])
    error_message = "deploy_environments has exactly the keys nonprod and prod."
  }
}

variable "session_environments" {
  description = "Per stack environment, the GitHub environments of munaxa-platform whose main-branch jobs run Testing sessions (aws-session.yml): their own CI role and a session-only deployer (finding H-3). Never prod."
  type        = map(list(string))
  default = {
    nonprod = ["aws-nonprod-session"]
  }

  validation {
    condition     = alltrue([for k in keys(var.session_environments) : k == "nonprod"])
    error_message = "Only nonprod has Testing sessions."
  }
}

variable "protected_vpc_ids" {
  description = "VPCs no deployer may change: the account's default VPC in eu-central-1 (the id munaxa-docs infra/terraform/bootstrap protects the same way)."
  type        = list(string)
  default     = ["vpc-0ed30515ad9631ea6"]
}

variable "budget_limit_usd" {
  description = "The account's monthly budget (owner decision, 29 Oct 2026)."
  type        = number
  default     = 50
}

variable "testing_budget_limit_usd" {
  description = "Testing's own monthly budget, on resources tagged Environment = nonprod (owner decision, 30 Oct 2026)."
  type        = number
  default     = 50
}

variable "budget_alert_emails" {
  type    = list(string)
  default = ["admin@munaxa.com", "alert@munaxa.com"]
}

variable "testing_session_cleanup" {
  description = "Testing's independent session cleanup (stack/session-cleanup.tf, Stage E blocker BE-2): widens the nonprod workload boundary for the cleanup role and lets the nonprod deployer manage the state machine and its alarm topic. Applied by root, before the stack apply that enables it."
  type        = bool
  # On (R-8, 18 Nov 2026): D-B2 (16 Nov) and D-B2R (18 Nov) applied these statements with
  # -var testing_session_cleanup=true, and the cleanup is live. A root plan without the flag would
  # otherwise remove them and break the nonprod session deployer and the cleanup role. Prod is
  # unaffected either way: every use is gated on the nonprod key. Pass false only to retire the
  # cleanup, in a reviewed plan.
  default = true
}

variable "testing_control_credential_delivery" {
  description = "Licence credentials delivered by Control (stack/control-credential-delivery.tf): widens the nonprod workload boundary so Control's task role can add a version to a munaxa-nonprod/*-control-token secret (PutSecretValue) and have Secrets Manager encrypt it (kms:GenerateDataKey). Write only; no read. Nonprod only. Applied by root, before the stack apply that sets control_credential_delivery."
  type        = bool
  # On (29 Nov 2026, owner approval 11:43 UTC, report 2026-11-29-control-credential-delivery): the
  # root connector made the nonprod boundary's default version v5 with exactly these two statements,
  # in this order. A root plan without the flag would otherwise remove them and break delivery. Prod
  # is unaffected either way: the statements are gated on the nonprod key. Pass false only to retire
  # delivery, in a reviewed plan.
  default = true
}

variable "testing_rds_restart_stop" {
  description = "Testing's RDS restart stop (stack/rds-restart-stop.tf): widens the nonprod workload boundary for its two roles, lets the nonprod deployer manage its EventBridge rule and pass its two roles, and lets the session deployer refresh the rule. Nonprod only; needs testing_session_cleanup. Applied by root, before the stack apply that sets rds_restart_stop_enabled = true."
  type        = bool
  # Off: merging this changes no bootstrap plan. The owner passes -var testing_rds_restart_stop=true
  # in the reviewed root plan (2 creates, 2 in-place updates), then makes it the default in a
  # follow-up PR once applied, as R-8 did for testing_session_cleanup.
  default = false

  validation {
    condition     = !var.testing_rds_restart_stop || var.testing_session_cleanup
    error_message = "testing_rds_restart_stop needs testing_session_cleanup: the restart stop's alarm uses the cleanup topic, and its boundary reads (rds:DescribeDBInstances, ecs:ListTasks) are the cleanup's."
  }
}

variable "maps_enabled" {
  description = "Munaxa's own map (maps.tf): the private maps bucket, its CloudFront distribution, the certificate for maps_host and the refresh workflow's publisher role. Applied by root."
  type        = bool
  # On (1 Dec 2026): the owner applied step 1 in CloudShell at cfdc2d6 (14 created). A root plan
  # without it would otherwise destroy the map. Pass false only to retire the map, in a reviewed plan.
  default = true
}

variable "maps_host_enabled" {
  description = "Serve the map on maps_host with its certificate. Only after the certificate is ISSUED (its validation record is in Cloudflare): CloudFront refuses a pending certificate."
  type        = bool
  # On: step 2 of the owner's map setup (1 Dec 2026) applies it once the certificate is issued.
  default = true

  validation {
    condition     = !var.maps_host_enabled || var.maps_enabled
    error_message = "maps_host_enabled needs maps_enabled."
  }
}

variable "maps_host" {
  description = "The map's public name, a CNAME in Cloudflare (DNS only) to the distribution. Shared by every environment."
  type        = string
  default     = "maps.munaxa.com"

  validation {
    condition     = can(regex("^[a-z0-9-]+(\\.[a-z0-9-]+)+$", var.maps_host))
    error_message = "maps_host is a single host name."
  }
}

variable "maps_allowed_origins" {
  description = "The web origins whose pages may read the map (CORS). The phone apps draw natively and send no Origin."
  type        = list(string)
  default = [
    "https://school.test.munaxa.com",
    "https://school.munaxa.com",
    "https://work.test.munaxa.com",
    "https://work.munaxa.com",
  ]

  validation {
    condition     = length(var.maps_allowed_origins) > 0 && alltrue([for o in var.maps_allowed_origins : can(regex("^https://[a-z0-9-]+(\\.[a-z0-9-]+)+$", o))])
    error_message = "Each origin is https://<host>, with no wildcard, path or port."
  }
}

variable "maps_publish_environment" {
  description = "The munaxa-platform GitHub environment whose maps-refresh.yml job on main may assume the maps publisher."
  type        = string
  default     = "maps-publish"

  validation {
    condition     = can(regex("^[A-Za-z0-9._-]+$", var.maps_publish_environment))
    error_message = "Use a single environment name, with no wildcard."
  }
}

variable "maps_budget_limit_usd" {
  description = "CloudFront's own monthly budget (maps.tf): alerts at 50 % actual and 100 % forecast. The map is expected to cost US$1 to 5 a month."
  type        = number
  default     = 10
}
