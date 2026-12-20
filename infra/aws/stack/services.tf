# The services of the shared environment, in the order they must come up:
#
#   Identity ──► Control (API, then portal) ──► Work, School, Docs (docs.tf)
#
# Identity issues the tokens Work and Control verify; Control is the licence source for Work,
# School and Docs. Products reach both over HTTPS by their public names, as an on-premises
# installation would, never by a private shortcut (shared AWS hosting ADR §2).
#
# A service exists only when its image digest is set; it runs only when services_enabled. With
# edge_enabled off (Testing between sessions) the task definitions stay registered and nothing runs.

locals {
  https = { for k, v in var.hosts : k => "https://${v}" if v != null }
  # A service is defined when its image is set, and running when services are enabled.
  defined  = { for k, v in var.images : k => v != "" }
  running  = var.services_enabled
  routed   = var.edge_enabled
  listener = var.edge_enabled ? aws_lb_listener.https[0].arn : null

  # The operator host is open only when something stands in front of it: operator source ranges
  # at the ALB (the AWS-native default, ../OPERATOR-ACCESS.md) or the optional Cloudflare Access,
  # whose token Control verifies. Otherwise rule 39 refuses every request.
  operator_open = var.operator_access != null || length(var.operator_cidrs) > 0
  # Control refuses operator tokens without mfa: true whenever Identity enforces MFA. The
  # operator_access validation makes this true whenever Control runs without Access.
  control_require_mfa = var.identity_security_config != null && try(var.identity_security_config.mfa_policy, "off") != "off"
  operator_access_environment = var.operator_access == null ? {} : {
    OPERATOR_ACCESS_TEAM_DOMAIN = var.operator_access.team_domain
    OPERATOR_ACCESS_AUDIENCE    = var.operator_access.audience
  }

  common = {
    prefix                     = local.prefix
    region                     = var.region
    cluster_arn                = aws_ecs_cluster.main.arn
    vpc_id                     = aws_vpc.main.id
    subnet_ids                 = [for s in aws_subnet.public : s.id]
    alb_security_group_id      = aws_security_group.alb.id
    database_security_group_id = aws_security_group.database.id
    secrets_kms_key_arn        = aws_kms_key.data.arn
    log_retention_days         = var.log_retention_days
  }

  # The ALB's egress, one rule per routed task group and port.
  routed_ports = merge(
    local.defined.identity_api ? { identity = { port = 4001, security_group_id = module.identity[0].security_group_id } } : {},
    local.defined.control_api ? { control-api = { port = 3100, security_group_id = module.control_api[0].security_group_id } } : {},
    local.defined.control_portal ? { control-portal = { port = 3200, security_group_id = module.control_portal[0].security_group_id } } : {},
    local.defined.work_api ? { work-api = { port = 3000, security_group_id = module.work_api[0].security_group_id } } : {},
    local.defined.work_admin ? { work-admin = { port = 3001, security_group_id = module.work_admin[0].security_group_id } } : {},
    local.defined.school_api ? { school-api = { port = 4000, security_group_id = module.school_api[0].security_group_id } } : {},
    local.defined.school_admin ? { school-admin = { port = 3000, security_group_id = module.school_admin[0].security_group_id } } : {},
    local.docs_defined ? { docs-api = { port = 3001, security_group_id = module.docs_api[0].security_group_id } } : {},
    local.docs_defined ? { docs-web = { port = 3000, security_group_id = module.docs_web[0].security_group_id } } : {},
    { for name, portal in local.work_portals_defined : name => { port = portal.port, security_group_id = module.work_portal[name].security_group_id } },
  )

  node_health = { for name, url in {
    identity    = "http://127.0.0.1:4001/api/auth/health/live"
    control-api = "http://127.0.0.1:3100/health/live"
    work-api    = "http://127.0.0.1:3000/health/live"
    school-api  = "http://127.0.0.1:4000/api/v1/health/live"
  } : name => ["CMD", "node", "-e", "fetch('${url}').then(r=>process.exit(r.ok?0:1),()=>process.exit(1))"] }
}

resource "aws_ecs_cluster" "main" {
  name = local.prefix

  setting {
    name  = "containerInsights"
    value = "disabled" # not deployed until approved (ADR §5)
  }
}

resource "aws_ecs_cluster_capacity_providers" "main" {
  cluster_name       = aws_ecs_cluster.main.name
  capacity_providers = ["FARGATE", "FARGATE_SPOT"]

  default_capacity_provider_strategy {
    capacity_provider = "FARGATE"
    weight            = 1
  }
}

# Private names for server-to-server calls that must not be public: the Control portal to the
# Control admin API, and the Work admin to the Work API. A Route 53 private zone, US$0.50 a month.
resource "aws_service_discovery_private_dns_namespace" "main" {
  name        = "${var.environment}.munaxa.internal"
  description = "Munaxa ${var.environment} private service names"
  vpc         = aws_vpc.main.id
}

# --- Identity ----------------------------------------------------------------------------------

# The hardened image's plain settings (AW-01; munaxa-identity packages/config). Nothing here is a
# secret: the key ring is MFA_ENCRYPTION_KEYS from the bundle, and Identity refuses to start if
# MFA_ENCRYPTION_PRIMARY_KID does not name an entry of it, if the ring is missing in production, or
# if an entry is the signing key or IDENTITY_SIGNING_SECRET.
#
# IDENTITY_PASSWORD_RESET is "disabled" here: Identity refuses `enabled` in production without a
# working email transport, and its default is `enabled`. identity_email_config (identity-email.tf)
# replaces it with "enabled" and the Resend transport settings, merged after this map.
locals {
  # Websites' idle limit (identity_session_idle_timeout); empty adds nothing.
  identity_idle_environment = var.identity_session_idle_timeout == "" ? {} : {
    SESSION_IDLE_TIMEOUT = var.identity_session_idle_timeout
  }

  identity_security_environment = var.identity_security_config == null ? {} : merge(
    {
      MFA_ENCRYPTION_PRIMARY_KID = var.identity_security_config.mfa_primary_kid
      MFA_POLICY                 = var.identity_security_config.mfa_policy
      IDENTITY_PASSWORD_RESET    = "disabled"
    },
    length(var.identity_security_config.mfa_privileged_roles) == 0 ? {} : {
      MFA_PRIVILEGED_ROLES = join(",", var.identity_security_config.mfa_privileged_roles)
    },
  )
}

# Company sign-in (identity_sso_config, munaxa-identity ADR-0007): the switch and the public client
# ids. The secrets are bundle keys (data.tf). Null adds nothing, so the environment is unchanged.
locals {
  identity_sso_environment = var.identity_sso_config == null ? {} : merge(
    { IDENTITY_SSO = "enabled" },
    var.identity_sso_config.microsoft_client_id == "" ? {} : { IDENTITY_SSO_MICROSOFT_CLIENT_ID = var.identity_sso_config.microsoft_client_id },
    var.identity_sso_config.google_client_id == "" ? {} : { IDENTITY_SSO_GOOGLE_CLIENT_ID = var.identity_sso_config.google_client_id },
  )
}

# Identity as an OIDC provider (identity_oidc_clients, munaxa-identity ADR-0008): the switch and the
# public client list in Identity's `id|organisation|uri uri;...` form. The secrets are their own
# secret, <env>/identity-oidc-clients (data.tf). Empty adds nothing, so the environment is unchanged.
# With cloud_setup (cloud-setup.tf), Docs' and Work's own `*` clients join the list, may invite,
# and may create organisations (IDENTITY_OIDC_ORGANISATION_CLIENTS).
locals {
  identity_oidc_invite_all = concat(var.identity_oidc_invite_clients, local.cloud_client_ids)

  identity_oidc_environment = length(var.identity_oidc_clients) == 0 ? {} : merge({
    IDENTITY_OIDC_PROVIDER = "enabled"
    IDENTITY_OIDC_CLIENTS = join(";", [
      for c in concat(var.identity_oidc_clients, local.cloud_oidc_clients) : "${c.client_id}|${c.organisation}|${join(" ", c.redirect_uris)}"
    ])
    }, length(local.identity_oidc_invite_all) == 0 ? {} : {
    IDENTITY_OIDC_ACCOUNT_INVITES = "enabled"
    IDENTITY_OIDC_INVITE_CLIENTS  = join(",", local.identity_oidc_invite_all)
    }, length(local.cloud_client_ids) == 0 ? {} : {
    IDENTITY_OIDC_ORGANISATION_CLIENTS = join(",", local.cloud_client_ids)
  })
}

module "identity" {
  source = "../modules/service"
  count  = local.defined.identity_api ? 1 : 0

  prefix                     = local.common.prefix
  region                     = local.common.region
  account_id                 = var.account_id
  cluster_arn                = local.common.cluster_arn
  vpc_id                     = local.common.vpc_id
  subnet_ids                 = local.common.subnet_ids
  alb_security_group_id      = local.common.alb_security_group_id
  admit_alb                  = true
  database_security_group_id = local.common.database_security_group_id
  secrets_kms_key_arn        = local.common.secrets_kms_key_arn
  log_retention_days         = local.common.log_retention_days

  name   = "identity"
  image  = var.images.identity_api
  cpu    = 512
  memory = 1024
  port   = 4001

  # The release 5277d71 environment, plus the hardened image's settings (AW-01) only when
  # identity_security_config is set; null leaves this map exactly as 5277d71 runs it.
  environment = merge({
    NODE_ENV                      = "production"
    PORT                          = "4001"
    IDENTITY_BASE_URL             = local.https.identity
    IDENTITY_AUTH_AUDIENCE        = "munaxa-work,munaxa-control"
    IDENTITY_SIGNING_ALGORITHM    = "ES256"
    IDENTITY_SIGNING_KID          = var.identity_signing_kid
    IDENTITY_DEFAULT_ORGANISATION = var.identity_default_organisation
    # Every origin a browser posts to /api/auth/* from: Identity's own, Work's and the operator's.
    CSRF_TRUSTED_ORIGINS = join(",", [local.https.identity, local.https.work, local.https.operator])
    LOG_PRETTY           = "false"
    # The ALB (and Cloudflare, with cloudflare_front) in front of Identity; without it every client
    # shares the proxy's address and so one per-IP login limiter (identity#2).
    TRUST_PROXY_HOPS = local.proxy_hops
  }, local.identity_idle_environment, local.identity_security_environment, local.identity_sso_environment, local.identity_oidc_environment, local.identity_email_environment, local.identity_work_grant_environment, local.identity_native_environment, local.identity_passkey_environment)
  secret_arn = aws_secretsmanager_secret.service["identity"].arn
  # local.identity_secret_keys (data.tf): MFA_ENCRYPTION_KEYS joins only with identity_security_config.
  secret_keys       = local.secret_keys["identity"]
  secret_version_id = lookup(var.secret_version_ids, "identity", "")
  # Identity as an OIDC provider: the relying parties' secrets from their own secret (data.tf).
  # The Docs client's secret from its own secret (docs_munaxa_sign_in), joined by Identity.
  extra_secrets = concat(length(var.identity_oidc_clients) == 0 ? [] : [{
    name       = "IDENTITY_OIDC_CLIENT_SECRETS"
    secret_arn = data.aws_secretsmanager_secret.identity_oidc_clients[0].arn
    key        = "IDENTITY_OIDC_CLIENT_SECRETS"
    version_id = lookup(var.secret_version_ids, "identity-oidc-clients", "")
  }], [for e in local.docs_munaxa_secret : merge(e, { name = "IDENTITY_OIDC_CLIENT_SECRETS_EXTRA" })], local.identity_cloud_secrets)

  # Identity's security state (rate limits, lockouts, MFA challenges and attempts, TOTP replay
  # markers, reauthentication markers, the permission cache) lives in one Redis-protocol store
  # (its ADR-0002). Two topologies, chosen by inputs and enforced by variables.tf:
  #
  #   Testing     one task with a Valkey sidecar on 127.0.0.1, password-protected, no persistence,
  #               no port mapping; a replacement resets the state, which ADR §1 accepts there.
  #   Production  several tasks, no sidecar, the shared ElastiCache group of identity-cache.tf
  #               (TLS, AUTH token), reached through the cache-client group on the service only.
  sidecars = var.valkey_image == "" ? [] : [{
    name                   = "valkey"
    image                  = var.valkey_image
    essential              = true
    user                   = "999:999"
    readonlyRootFilesystem = false # writes its config file to /tmp
    linuxParameters        = { capabilities = { add = [], drop = ["ALL"] } }
    entryPoint             = ["sh", "-c"]
    command = [join(" && ", [
      "umask 077",
      "printf 'requirepass %s\\n' \"$REDIS_PASSWORD\" > /tmp/valkey.conf",
      "exec valkey-server /tmp/valkey.conf --bind 127.0.0.1 --port 6379 --protected-mode yes --maxmemory 128mb --maxmemory-policy noeviction --save '' --appendonly no",
    ])]
    secrets = [{
      name      = "REDIS_PASSWORD"
      valueFrom = "${aws_secretsmanager_secret.service["identity"].arn}:REDIS_PASSWORD::${lookup(var.secret_version_ids, "identity", "")}"
    }]
    healthCheck = {
      command     = ["CMD-SHELL", "valkey-cli -a \"$REDIS_PASSWORD\" --no-auth-warning ping | grep -q PONG"]
      interval    = 10
      timeout     = 3
      retries     = 5
      startPeriod = 10
    }
    logConfiguration = {
      logDriver = "awslogs"
      options = {
        awslogs-group         = "/munaxa/${var.environment}/identity"
        awslogs-region        = var.region
        awslogs-stream-prefix = "valkey"
      }
    }
  }]
  depends_on_sidecars  = var.valkey_image == "" ? [] : ["valkey"]
  health_check_command = local.node_health["identity"]

  create_service = local.running
  desired_count  = var.desired_counts["identity"]

  # With the sidecar every task has its own store. ECS's default rolling deployment (100 % / 200 %)
  # starts the new task before it stops the old one, so for a few minutes two tasks would serve
  # from two independent stores. 0 % / 100 % takes the old task out of the target group before a
  # new one can serve (the old one may still be draining when the new one starts; only the ALB,
  # Identity's one way in, keeps them from serving together): about one to two minutes of Identity
  # downtime per deployment in Testing (README, "Identity in Testing: deployments"). The circuit
  # breaker still rolls a failed deployment back. The shared cache needs neither: ECS's defaults.
  single_task_store                  = var.valkey_image != ""
  deployment_minimum_healthy_percent = var.valkey_image != "" ? 0 : null
  deployment_maximum_percent         = var.valkey_image != "" ? 100 : null

  # Only the ECS service's tasks may reach the shared cache. The probe and bootstrap tasks run with
  # module.identity's own group (output run_task_network.identity_group), which the cache does not admit.
  extra_security_group_ids = local.identity_cache ? [aws_security_group.identity_cache_client[0].id] : []
  connect_database         = true
  routed                   = local.routed
  listener_arn             = local.listener
  health_check_path        = "/api/auth/health/ready"
  routes = concat(
    local.operator_open ? [{ priority = 30, hosts = [var.hosts.operator], paths = ["/api/auth/*"], source_ips = var.operator_cidrs }] : [],
    [
      { priority = 40, hosts = [var.hosts.identity] },
      { priority = 50, hosts = [var.hosts.work], paths = ["/api/auth/*"] },
    ],
  )
}

# --- Control -----------------------------------------------------------------------------------
#
# The licence signing key is an asymmetric KMS key the API may only sign with (Control ADR-0008,
# proposed). If that ADR is declined, replace this with the init-container volume of ADR-0003.

# The key policy names only the account; the Control API task role's own policy grants kms:Sign on
# this key and nothing else (a key policy cannot name a role that does not exist yet, and the role
# is created with the service).
resource "aws_kms_key" "licence" {
  count = local.defined.control_api ? 1 : 0

  description              = "${local.prefix} Munaxa Control licence signing key (ADR-0008); the private half never leaves KMS"
  customer_master_key_spec = "ECC_NIST_P256"
  key_usage                = "SIGN_VERIFY"
  deletion_window_in_days  = 30

  # Every licence Control has issued verifies against this key. Removing the Control image from
  # tfvars would otherwise schedule it for deletion; now the plan fails instead. Retiring it is a
  # reviewed change that removes this line first.
  lifecycle {
    prevent_destroy = true
  }
}

# Least privilege (ADR-0008): the account administers the key but cannot sign with it; only the
# control-api task role signs, and only ES256 digests. A separate resource, because the task
# role's own policy names the key. The account keeps kms:PutKeyPolicy, so the key stays
# recoverable; no grant can hand signing to anyone else.
resource "aws_kms_key_policy" "licence" {
  count = local.defined.control_api ? 1 : 0

  key_id = aws_kms_key.licence[0].id
  policy = jsonencode(local.licence_policy)
}

locals {
  licence_policy = !local.defined.control_api ? null : {
    Version = "2012-10-17"
    Statement = [
      {
        Sid       = "AccountAdministersNotSigns"
        Effect    = "Allow"
        Principal = { AWS = "arn:aws:iam::${var.account_id}:root" }
        Action = [
          "kms:DescribeKey",
          "kms:GetKeyPolicy",
          "kms:GetKeyRotationStatus", # Terraform reads it on every refresh (finding P10)
          "kms:PutKeyPolicy",
          "kms:ListKeyPolicies",
          "kms:GetPublicKey",
          "kms:ListGrants",
          "kms:RevokeGrant",
          "kms:ListResourceTags",
          "kms:TagResource",
          "kms:UntagResource",
          "kms:CreateAlias",
          "kms:UpdateAlias",
          "kms:DeleteAlias",
          "kms:UpdateKeyDescription",
          "kms:EnableKey",
          "kms:DisableKey",
          "kms:ScheduleKeyDeletion",
          "kms:CancelKeyDeletion",
        ]
        Resource = "*"
      },
      {
        Sid       = "ControlApiSignsLicences"
        Effect    = "Allow"
        Principal = { AWS = module.control_api[0].task_role_arn }
        Action    = "kms:Sign"
        Resource  = "*"
        Condition = {
          StringEquals = {
            "kms:SigningAlgorithm" = "ECDSA_SHA_256"
            "kms:MessageType"      = "DIGEST"
          }
        }
      },
      {
        Sid       = "NoOtherSigner"
        Effect    = "Deny"
        Principal = { AWS = "*" }
        Action    = "kms:Sign"
        Resource  = "*"
        Condition = { ArnNotEquals = { "aws:PrincipalArn" = module.control_api[0].task_role_arn } }
      },
      {
        Sid       = "NoGrants"
        Effect    = "Deny"
        Principal = { AWS = "*" }
        Action    = "kms:CreateGrant"
        Resource  = "*"
      },
    ]
  }
}

resource "aws_kms_alias" "licence" {
  count = local.defined.control_api ? 1 : 0

  name          = "alias/${local.prefix}-control-licence"
  target_key_id = aws_kms_key.licence[0].key_id
}

module "control_api" {
  source = "../modules/service"
  count  = local.defined.control_api ? 1 : 0

  prefix                     = local.common.prefix
  region                     = local.common.region
  account_id                 = var.account_id
  cluster_arn                = local.common.cluster_arn
  vpc_id                     = local.common.vpc_id
  subnet_ids                 = local.common.subnet_ids
  alb_security_group_id      = local.common.alb_security_group_id
  admit_alb                  = true
  database_security_group_id = local.common.database_security_group_id
  secrets_kms_key_arn        = local.common.secrets_kms_key_arn
  log_retention_days         = local.common.log_retention_days

  name   = "control-api"
  image  = var.images.control_api
  cpu    = 256
  memory = 512
  port   = 3100

  environment = merge(local.operator_access_environment, {
    NODE_ENV                   = "production"
    PORT                       = "3100"
    OPERATOR_AUTH_ISSUER       = local.https.identity
    OPERATOR_AUTH_AUDIENCE     = "munaxa-control"
    OPERATOR_AUTH_PUBLIC_KEYS  = var.identity_public_keys
    OPERATOR_ORGANISATION_ID   = var.control_operator_organisation_id
    OPERATOR_REQUIRE_MFA       = local.control_require_mfa ? "true" : "false"
    OPERATOR_SUBJECT_ALLOWLIST = join(",", var.control_operator_subjects)
    LICENCE_SIGNING_BACKEND    = "KMS"
    LICENCE_SIGNING_KMS_KEY_ID = aws_kms_key.licence[0].arn
    LICENCE_SIGNING_PUBLIC_KEY = var.control_licence_public_key
    LICENCE_SIGNING_KID        = var.control_licence_kid
    LICENCE_SIGNING_ALGORITHM  = "ES256"
    TRUST_PROXY_HOPS           = local.proxy_hops # the ALB, and Cloudflare with cloudflare_front
  }, local.control_credential_delivery_environment, local.control_email_environment)
  secret_arn        = aws_secretsmanager_secret.service["control-api"].arn
  secret_keys       = local.secret_keys["control-api"]
  secret_version_id = lookup(var.secret_version_ids, "control-api", "")

  task_role_policy_json = jsonencode({
    Version = "2012-10-17"
    Statement = concat([{
      Sid      = "SignLicences"
      Effect   = "Allow"
      Action   = ["kms:Sign"]
      Resource = [aws_kms_key.licence[0].arn]
      Condition = {
        StringEquals = {
          "kms:SigningAlgorithm" = "ECDSA_SHA_256"
          "kms:MessageType"      = "DIGEST"
        }
      }
    }], local.control_credential_delivery_statements) # control-credential-delivery.tf
  })

  health_check_command = local.node_health["control-api"]
  create_service       = local.running
  desired_count        = var.desired_counts["control-api"]
  connect_database     = true
  routed               = local.routed
  listener_arn         = local.listener
  health_check_path    = "/health/ready"
  # Only Control's product-facing surface is public. ALB path patterns match case-sensitively and
  # Express routes do not, so a deny on /api/v1/admin/* alone would let /API/v1/Admin/* through:
  # the public host forwards these prefixes and rule 21 refuses everything else.
  routes = [{
    priority = 20
    hosts    = [var.hosts.control_api]
    paths    = ["/api/v1/products/*", "/api/v1/licensing/*", "/health/*"]
  }]

  discovery_namespace_id     = aws_service_discovery_private_dns_namespace.main.id
  register_discovery         = true
  ingress_security_group_ids = local.defined.control_portal ? { control-portal = module.control_portal[0].security_group_id } : {}
}

# The release job: migrations and runtime grants as control_owner (Control deployment.md). Run once
# per release by the deploy workflow, before the new API version.
module "control_migrate" {
  source = "../modules/service"
  count  = local.defined.control_migrate ? 1 : 0

  prefix                     = local.common.prefix
  region                     = local.common.region
  account_id                 = var.account_id
  cluster_arn                = local.common.cluster_arn
  vpc_id                     = local.common.vpc_id
  subnet_ids                 = local.common.subnet_ids
  database_security_group_id = local.common.database_security_group_id
  secrets_kms_key_arn        = local.common.secrets_kms_key_arn
  log_retention_days         = local.common.log_retention_days

  name                     = "control-migrate"
  image                    = var.images.control_migrate
  readonly_root_filesystem = false
  environment              = { NODE_ENV = "production" }
  secret_arn               = aws_secretsmanager_secret.service["control-migrate"].arn
  secret_keys              = local.secret_keys["control-migrate"]
  secret_version_id        = lookup(var.secret_version_ids, "control-migrate", "")

  create_service   = false
  connect_database = true
}

module "control_portal" {
  source = "../modules/service"
  count  = local.defined.control_portal ? 1 : 0

  prefix                = local.common.prefix
  region                = local.common.region
  account_id            = var.account_id
  cluster_arn           = local.common.cluster_arn
  vpc_id                = local.common.vpc_id
  subnet_ids            = local.common.subnet_ids
  alb_security_group_id = local.common.alb_security_group_id
  admit_alb             = true
  log_retention_days    = local.common.log_retention_days

  name                     = "control-portal"
  image                    = var.images.control_portal
  port                     = 3200
  readonly_root_filesystem = false # Next.js writes its cache
  environment = merge(local.operator_access_environment, {
    NODE_ENV        = "production"
    PORT            = "3200"
    HOSTNAME        = "0.0.0.0"
    CONTROL_API_URL = "http://control-api.${aws_service_discovery_private_dns_namespace.main.name}:3100"
  })

  create_service    = local.running
  desired_count     = var.desired_counts["control-portal"]
  routed            = local.routed
  listener_arn      = local.listener
  health_check_path = "/healthz" # answers without a session (and without an Access token when Access is used)
  routes = local.operator_open ? [
    { priority = 31, hosts = [var.hosts.operator], source_ips = var.operator_cidrs },
  ] : []
  egress_to = local.defined.control_api ? { control-api = { port = 3100, security_group_id = module.control_api[0].security_group_id } } : {}
}

# Control's hourly sweep (deployment.md "The sweep"): the API image with sweep.js. Production
# only; Testing runs it by hand in a session.
resource "aws_scheduler_schedule" "control_sweep" {
  count = local.defined.control_api && var.environment == "prod" && local.running ? 1 : 0

  name                = "${local.prefix}-control-sweep"
  schedule_expression = "rate(1 hour)"

  flexible_time_window {
    mode = "OFF"
  }

  target {
    arn      = aws_ecs_cluster.main.arn
    role_arn = aws_iam_role.scheduler[0].arn

    ecs_parameters {
      task_definition_arn = module.control_api[0].task_definition_arn
      launch_type         = "FARGATE"
      network_configuration {
        subnets          = local.common.subnet_ids
        security_groups  = [module.control_api[0].security_group_id]
        assign_public_ip = true
      }
    }

    input = jsonencode({
      containerOverrides = [{ name = "control-api", command = ["node", "dist/sweep.js"] }]
    })
  }
}

resource "aws_iam_role" "scheduler" {
  count = local.defined.control_api && var.environment == "prod" && local.running ? 1 : 0

  name                 = "${local.prefix}-scheduler"
  path                 = "/munaxa-shared/"
  permissions_boundary = "arn:aws:iam::${var.account_id}:policy/munaxa-shared/munaxa-shared-workload-boundary"
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Principal = { Service = "scheduler.amazonaws.com" }
      Action    = "sts:AssumeRole"
      Condition = { StringEquals = { "aws:SourceAccount" = var.account_id } }
    }]
  })
}

resource "aws_iam_role_policy" "scheduler" {
  count = local.defined.control_api && var.environment == "prod" && local.running ? 1 : 0

  name = "run-control-sweep"
  role = aws_iam_role.scheduler[0].id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect    = "Allow"
        Action    = "ecs:RunTask"
        Resource  = [replace(module.control_api[0].task_definition_arn, "/:\\d+$/", ":*")]
        Condition = { ArnEquals = { "ecs:cluster" = aws_ecs_cluster.main.arn } }
      },
      {
        Effect   = "Allow"
        Action   = "iam:PassRole"
        Resource = compact([module.control_api[0].execution_role_arn, module.control_api[0].task_role_arn])
      },
    ]
  })
}

# --- Work --------------------------------------------------------------------------------------

module "work_api" {
  source = "../modules/service"
  count  = local.defined.work_api ? 1 : 0

  prefix                     = local.common.prefix
  region                     = local.common.region
  account_id                 = var.account_id
  cluster_arn                = local.common.cluster_arn
  vpc_id                     = local.common.vpc_id
  subnet_ids                 = local.common.subnet_ids
  alb_security_group_id      = local.common.alb_security_group_id
  admit_alb                  = true
  database_security_group_id = local.common.database_security_group_id
  secrets_kms_key_arn        = local.common.secrets_kms_key_arn
  log_retention_days         = local.common.log_retention_days

  name   = "work-api"
  image  = var.images.work_api
  cpu    = 256
  memory = 512
  port   = 3000

  # The grant rollout flags (work-grant-transport.tf) only when work_grant_transport is set; push
  # notifications (work-push.tf) only when work_push_notifications is.
  environment = merge({
    NODE_ENV = "production"
    # Must equal Identity's IDENTITY_BASE_URL character for character; nothing checks it at boot.
    PLATFORM_AUTH_ISSUER      = local.https.identity
    PLATFORM_AUTH_AUDIENCE    = "munaxa-work"
    PLATFORM_AUTH_ALGORITHM   = "ES256"
    PLATFORM_AUTH_PUBLIC_KEYS = var.identity_public_keys
    # Production refuses NONE (work#24). Control is the licence source for hosted Work.
    LICENSING_MODE    = "CONTROL_PLANE"
    CONTROL_PLANE_URL = local.https.control_api
    # Work serves its OpenAPI document unless told not to (packages/config defaults it on).
    OPENAPI_ENABLED = "false"
    # Company and employee documents (storage.tf). Credentials come from the task role; no key.
    DOCUMENTS_STORAGE   = "s3"
    DOCUMENTS_S3_BUCKET = local.work_files_bucket.bucket
    DOCUMENTS_S3_REGION = var.region
    # Without it the per-address limits see the ALB's address, so one busy client used up the
    # anonymous budget for everybody (2026-12-13 speed and security audit, S-2).
    TRUST_PROXY_HOPS = local.proxy_hops
  }, local.work_grant_environment, local.work_push_environment, local.work_cloud_environment)
  secret_arn = aws_secretsmanager_secret.service["work-api"].arn

  # Its own tenants' document objects only: Work keys every file tenants/<tenantId>/documents/<id>.
  task_role_policy_json = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid      = "TenantDocuments"
        Effect   = "Allow"
        Action   = ["s3:PutObject", "s3:GetObject"]
        Resource = ["${local.work_files_bucket.arn}/tenants/*"]
      },
      # A cancelled cloud customer's files, every stored version, once Control's 90 days are up
      # (munaxa-work#189 CloudDeletionWorker): the bucket keeps old versions, so a plain delete
      # would leave them.
      {
        Sid      = "DeleteCancelledTenantDocuments"
        Effect   = "Allow"
        Action   = ["s3:DeleteObject", "s3:DeleteObjectVersion"]
        Resource = ["${local.work_files_bucket.arn}/tenants/*"]
      },
      {
        Sid       = "ListTenantDocumentVersions"
        Effect    = "Allow"
        Action    = ["s3:ListBucketVersions"]
        Resource  = [local.work_files_bucket.arn]
        Condition = { StringLike = { "s3:prefix" = ["tenants/*"] } }
      },
    ]
  })
  # CONTROL_PLANE_TOKEN from its own secret once Control delivers it (control-credential-delivery.tf).
  secret_keys       = [for k in local.secret_keys["work-api"] : k if !(k == "CONTROL_PLANE_TOKEN" && contains(keys(local.control_token_secret), "work-api"))]
  secret_version_id = lookup(var.secret_version_ids, "work-api", "")
  extra_secrets     = concat(contains(keys(local.control_token_secret), "work-api") ? [local.control_token_secret["work-api"]] : [], local.work_cloud_secrets)

  health_check_command = local.node_health["work-api"]
  create_service       = local.running
  desired_count        = var.desired_counts["work-api"]
  connect_database     = true
  routed               = local.routed
  listener_arn         = local.listener
  health_check_path    = "/health/ready"
  # Work serves its health routes outside /api/v1, so without rule 49 the work host sends
  # /health/ready to work-admin (rule 52). Rule 49 forwards that exact path, GET only, so the smoke
  # test reads readiness from outside, as it does for Identity, Control and School. /health/ready
  # answers 200 {"status":"ok"} or a 503 problem+json whose detail is "Not ready: the database is
  # unreachable." with its instance, requestId and correlationId; neither carries a version, a
  # build or a dependency list. /health (which does) and /health/live stay unrouted.
  # Rule 48: the fingerprint Attendance Connector's host (var.connector_host), its three POST
  # calls only (work apps/api/src/fingerprint); every other path on that host gets the default 404.
  routes = concat(
    var.connector_host == null ? [] : [
      { priority = 48, hosts = [var.connector_host], paths = ["/api/v1/connector/*"], methods = ["POST"] },
    ],
    [
      { priority = 49, hosts = [var.hosts.work], paths = ["/health/ready"], methods = ["GET"] },
      { priority = 51, hosts = [var.hosts.work], paths = ["/api/v1/*"] },
    ],
  )

  discovery_namespace_id = aws_service_discovery_private_dns_namespace.main.id
  register_discovery     = true
  # The admin and the self-service portals (work-portals.tf) call the API over the private name.
  ingress_security_group_ids = merge(
    local.defined.work_admin ? { work-admin = module.work_admin[0].security_group_id } : {},
    { for name, _ in local.work_portals_defined : name => module.work_portal[name].security_group_id },
  )
}

module "work_admin" {
  source = "../modules/service"
  count  = local.defined.work_admin ? 1 : 0

  prefix                = local.common.prefix
  region                = local.common.region
  account_id            = var.account_id
  cluster_arn           = local.common.cluster_arn
  vpc_id                = local.common.vpc_id
  subnet_ids            = local.common.subnet_ids
  alb_security_group_id = local.common.alb_security_group_id
  admit_alb             = true
  log_retention_days    = local.common.log_retention_days

  name                     = "work-admin"
  image                    = var.images.work_admin
  port                     = 3001
  readonly_root_filesystem = false # Next.js writes its cache
  environment = merge({
    NODE_ENV             = "production"
    PORT                 = "3001"
    WORK_API_URL         = "http://work-api.${aws_service_discovery_private_dns_namespace.main.name}:3000"
    PLATFORM_SIGN_IN_URL = "${local.https.work}/api/auth/login"
  }, local.work_mobile_environment)

  create_service    = local.running
  desired_count     = var.desired_counts["work-admin"]
  routed            = local.routed
  listener_arn      = local.listener
  health_check_path = "/"
  routes            = [{ priority = 52, hosts = [var.hosts.work] }]
  egress_to         = local.defined.work_api ? { work-api = { port = 3000, security_group_id = module.work_api[0].security_group_id } } : {}
}

# --- School ------------------------------------------------------------------------------------
#
# School still runs its own JWT authentication (no Identity integration yet). Its admin bakes
# NEXT_PUBLIC_API_URL into the image at build time, so each environment has its own admin build
# (publish workflow input), served on the same host as the API so the browser stays same-origin.

# Sign in with Munaxa Identity for School (school_identity_sign_in, munaxa-school#32). Empty keeps
# staff passwords on and adds nothing else. The client secrets are a school-api bundle key (data.tf).
locals {
  # Munaxa-only for staff once Identity sign-in is wired (munaxa-school#33); parents and students
  # keep their passwords. Without Identity, staff passwords stay on: School refuses to start
  # Munaxa-only with nothing to sign in through.
  school_identity_environment = merge(length(var.school_identity_sign_in) == 0 ? {
    STAFF_PASSWORD_SIGN_IN = "enabled"
    } : {
    STAFF_PASSWORD_SIGN_IN        = var.password_sign_in_emergency ? "emergency" : "disabled"
    IDENTITY_SIGN_IN              = "enabled"
    IDENTITY_ISSUER               = local.https.identity
    IDENTITY_SIGN_IN_REDIRECT_URI = "${local.https.school}/api/v1/auth/identity/callback"
    IDENTITY_SIGN_IN_CLIENTS      = join(";", [for s in var.school_identity_sign_in : "${s.school}|${s.client_id}|${s.organisation}"])
    IDENTITY_PUBLIC_KEYS          = var.identity_public_keys
    },
    # The staff apps (munaxa-school#48): a sealed hand-off back to the app, keyed from
    # JWT_REFRESH_SECRET, which the school-api bundle already holds.
    length(var.school_app_sign_in.returns) == 0 ? {} : {
      IDENTITY_APP_REDIRECT_URI = join(",", var.school_app_sign_in.returns)
    },
    length(var.school_app_sign_in.returns) > 0 && var.school_app_sign_in.test_schemes ? {
      IDENTITY_APP_TEST_SCHEMES = "allowed"
  } : {})
}

module "school_api" {
  source = "../modules/service"
  count  = local.defined.school_api ? 1 : 0

  prefix                     = local.common.prefix
  region                     = local.common.region
  account_id                 = var.account_id
  cluster_arn                = local.common.cluster_arn
  vpc_id                     = local.common.vpc_id
  subnet_ids                 = local.common.subnet_ids
  alb_security_group_id      = local.common.alb_security_group_id
  admit_alb                  = true
  database_security_group_id = local.common.database_security_group_id
  secrets_kms_key_arn        = local.common.secrets_kms_key_arn
  log_retention_days         = local.common.log_retention_days

  name   = "school-api"
  image  = var.images.school_api
  cpu    = 256
  memory = 512
  port   = 4000

  environment = merge({
    NODE_ENV            = "production"
    PORT                = "4000"
    API_GLOBAL_PREFIX   = "api"
    API_VERSION         = "v1"
    CORS_ORIGINS        = local.https.school
    JWT_ACCESS_TTL      = "900"
    JWT_REFRESH_TTL     = "2592000"
    EMAIL_SENDER_DOMAIN = "mail.munaxa.com"
    # Production refuses DATABASE licensing (school#18). Control is the licence source.
    LICENSING_MODE    = "CONTROL_PLANE"
    CONTROL_PLANE_URL = local.https.control_api
    # File storage (storage.tf). Credentials come from the task role (school#21); no key is set.
    AWS_S3_BUCKET = local.school_files_bucket.bucket
    AWS_REGION    = var.region
  }, local.school_identity_environment)
  secret_arn = aws_secretsmanager_secret.service["school-api"].arn

  # Its own tenants' objects only: School writes every object under tenants/<tenantId>/.
  task_role_policy_json = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "TenantObjects"
        Effect = "Allow"
        # DeleteObjectVersion: a cancelled cloud school's files, every stored version, once
        # Control's 90 days are up (munaxa-school#68 DeletionWorker).
        Action   = ["s3:PutObject", "s3:GetObject", "s3:DeleteObject", "s3:DeleteObjectVersion"]
        Resource = ["${local.school_files_bucket.arn}/tenants/*"]
      },
      {
        Sid      = "BucketListing"
        Effect   = "Allow"
        Action   = ["s3:ListBucket"]
        Resource = [local.school_files_bucket.arn]
      },
      {
        Sid       = "ListTenantObjectVersions"
        Effect    = "Allow"
        Action    = ["s3:ListBucketVersions"]
        Resource  = [local.school_files_bucket.arn]
        Condition = { StringLike = { "s3:prefix" = ["tenants/*"] } }
      },
    ]
  })
  # CONTROL_PLANE_TOKEN from its own secret once Control delivers it (control-credential-delivery.tf).
  secret_keys       = [for k in local.secret_keys["school-api"] : k if !(k == "CONTROL_PLANE_TOKEN" && contains(keys(local.control_token_secret), "school-api"))]
  secret_version_id = lookup(var.secret_version_ids, "school-api", "")
  extra_secrets     = contains(keys(local.control_token_secret), "school-api") ? [local.control_token_secret["school-api"]] : []

  health_check_command = local.node_health["school-api"]
  create_service       = local.running
  desired_count        = var.desired_counts["school-api"]
  connect_database     = true
  routed               = local.routed
  listener_arn         = local.listener
  health_check_path    = "/api/v1/health/ready"
  # /api/v1/* only: the admin serves its own /api/health, and proxies /api/v1/* itself in development.
  routes = [{ priority = 60, hosts = [var.hosts.school], paths = ["/api/v1/*"] }]
}

module "school_admin" {
  source = "../modules/service"
  count  = local.defined.school_admin ? 1 : 0

  prefix                = local.common.prefix
  region                = local.common.region
  account_id            = var.account_id
  cluster_arn           = local.common.cluster_arn
  vpc_id                = local.common.vpc_id
  subnet_ids            = local.common.subnet_ids
  alb_security_group_id = local.common.alb_security_group_id
  admit_alb             = true
  log_retention_days    = local.common.log_retention_days

  name                     = "school-admin"
  image                    = var.images.school_admin
  port                     = 3000
  readonly_root_filesystem = false # Next.js writes its cache
  environment = {
    NODE_ENV = "production"
    PORT     = "3000"
    HOSTNAME = "0.0.0.0"
  }

  create_service    = local.running
  desired_count     = var.desired_counts["school-admin"]
  routed            = local.routed
  listener_arn      = local.listener
  health_check_path = "/login"
  routes            = [{ priority = 61, hosts = [var.hosts.school] }]
}
