# Production. Created only after Testing has passed and the owner approves the production gate.
# No secret, credential or tenant data in this file.

environment = "prod"
account_id  = "229251310592" # until member accounts exist (owner decision pending)
vpc_cidr    = "10.131.0.0/16"

edge_enabled     = false
services_enabled = false

hosts = {
  identity    = "id.munaxa.com"
  control_api = "control-api.munaxa.com"
  operator    = "operator.munaxa.com"
  work        = "work.munaxa.com"
  school      = "school.munaxa.com"
}
certificate_domains = [
  "id.munaxa.com",
  "control-api.munaxa.com",
  "operator.munaxa.com",
  "work.munaxa.com",
  "school.munaxa.com",
]

operator_cidrs = []

database_backup_retention_days = 35
database_deletion_protection   = true
log_retention_days             = 30

# Two of each API so a deployment or a lost task does not take a product down.
desired_counts = {
  identity       = 2
  control-api    = 2
  control-portal = 1
  work-api       = 2
  work-admin     = 1
  school-api     = 2
  school-admin   = 1
}

images = {}

# Identity MFA for production. Control requires operator MFA, so production Identity asks Munaxa's
# Control staff for a second factor at sign-in. Customers choose two-step for themselves (owner,
# 1 Dec 2026; munaxa-identity ADR-0014): Work no longer requires it for its sensitive permissions, so
# no Work role is listed. Code only: before services_enabled = true the owner writes the key ring
# entry "mfa-prod-2026-12=<32 random bytes, base64url>" as MFA_ENCRYPTION_KEYS into
# munaxa-prod/identity (the MFA custody procedure), and the key never appears here. Identity still
# needs the key ring for the people who turn two-step on themselves.
identity_security_config = {
  mfa_primary_kid = "mfa-prod-2026-12"
  mfa_policy      = "privileged"
  mfa_privileged_roles = [
    "control-operator-admin",
    "control-operator-viewer",
  ]
}

# Production starts with both new images, so neither rollout flag is set (Identity omits Work grants
# from the token, Work refuses token grants). The organisation role API stays disabled until the
# owner has created Work's product credential in munaxa-prod/identity and munaxa-prod/work-api
# (work-grant-transport.tf); Identity refuses to start in production with it enabled and no
# credential.
identity_organisation_api = "disabled"

# Warnings when a site is down, answers with errors, or the database fills up (app-alarms.tf, owner
# 24 Dec 2026). The email subscription to the alerts topic is an operator action after the apply.
app_alarms = true
