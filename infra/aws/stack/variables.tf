# --- Where -------------------------------------------------------------------------------------

variable "environment" {
  description = "nonprod (on-demand Testing) or prod."
  type        = string

  validation {
    condition     = contains(["nonprod", "prod"], var.environment)
    error_message = "environment is nonprod or prod."
  }
}

variable "account_id" {
  description = "The AWS account this environment lives in. 229251310592 until member accounts exist (owner decision pending)."
  type        = string

  validation {
    condition     = can(regex("^[0-9]{12}$", var.account_id))
    error_message = "account_id is a 12-digit AWS account id."
  }
}

variable "region" {
  type    = string
  default = "eu-central-1"

  validation {
    condition     = var.region == "eu-central-1"
    error_message = "Munaxa is hosted in eu-central-1 only."
  }
}

variable "deployer_role_arn" {
  description = "The shared deployer (bootstrap/) that GitHub Actions assumes. Null only for local validate."
  type        = string
  default     = null
}

variable "deployer_session_name" {
  type    = string
  default = "terraform"

  validation {
    condition     = can(regex("^[\\w+=,.@-]{2,64}$", var.deployer_session_name))
    error_message = "deployer_session_name must be a valid STS session name."
  }
}

variable "vpc_cidr" {
  description = "A /16 that overlaps nothing else (Docs Production is 10.121.0.0/16)."
  type        = string

  validation {
    condition     = can(cidrhost(var.vpc_cidr, 0)) && endswith(var.vpc_cidr, "/16") && var.vpc_cidr != "10.121.0.0/16"
    error_message = "vpc_cidr is a /16 other than Docs Production's 10.121.0.0/16."
  }
}

# --- Stages ------------------------------------------------------------------------------------
#
# The persistent layer (network, database, keys, secret containers, log groups, cluster) always
# exists. The two switches below are what an on-demand Testing session turns on and off.

variable "edge_enabled" {
  description = "The ALB, its listeners and the certificate validation wait. Off between Testing sessions."
  type        = bool
  default     = false
}

variable "edge_dns_name" {
  description = "Testing only: a stable DNS name for the ALB (a public Route 53 zone of that name, delegated once from Cloudflare). While edge_enabled, its apex is an alias of the current ALB, so the Cloudflare CNAMEs point here once and never change at a session start. Empty: no zone, no record."
  type        = string
  default     = ""

  validation {
    condition     = var.edge_dns_name == "" || can(regex("^[a-z0-9-]+\\.munaxa\\.com$", var.edge_dns_name))
    error_message = "edge_dns_name is empty or one label under munaxa.com (for example testing-edge.munaxa.com)."
  }

  validation {
    condition     = var.edge_dns_name == "" || var.environment == "nonprod"
    error_message = "edge_dns_name is for Testing (nonprod) only; production DNS points at its own ALB."
  }
}

variable "services_enabled" {
  description = "Create the ECS services (desired counts below). Off between Testing sessions."
  type        = bool
  default     = false
}

variable "desired_counts" {
  description = "Tasks per service while services_enabled. Production runs at least two of each API."
  type        = map(number)
  default = {
    identity       = 1
    control-api    = 1
    control-portal = 1
    work-api       = 1
    work-admin     = 1
    school-api     = 1
    school-admin   = 1
  }
}

# --- Names -------------------------------------------------------------------------------------

variable "hosts" {
  description = "Public host names, each a CNAME in Cloudflare to the ALB (owner action; DNS is never changed here)."
  type = object({
    identity    = string           # Identity's own origin: IDENTITY_BASE_URL, the token issuer
    control_api = string           # products reach Control here; the admin API is refused on it
    operator    = string           # Control portal + /api/auth/* (Identity), restricted to the operator network
    work        = string           # Work admin, /api/v1/* (Work API), /api/auth/* (Identity): one origin (Identity ADR-0004)
    school      = string           # School admin, /api/* (School API)
    docs        = optional(string) # Docs web, /api/v1/preview/stream* (Docs API). Unset: no Docs in this environment
  })

  validation {
    condition     = alltrue([for h in values(var.hosts) : h == null || can(regex("^([a-z0-9]([a-z0-9-]*[a-z0-9])?\\.)+munaxa\\.com$", h))])
    error_message = "Every host is a lowercase name under munaxa.com."
  }
}

variable "connector_host" {
  description = "Host the fingerprint Attendance Connector posts to (munaxa-work apps/connector DEFAULT_ADDRESS, https://sync.munaxa.com). Rule 48 forwards POST /api/v1/connector/* on it to work-api, nothing else. The name is not on the ACM certificate: Cloudflare proxies it (orange cloud, its own edge certificate) and reaches the ALB over HTTPS. A CNAME in Cloudflare to the ALB is an owner action. Unset: no rule."
  type        = string
  default     = null

  validation {
    condition     = var.connector_host == null || can(regex("^([a-z0-9]([a-z0-9-]*[a-z0-9])?\\.)+munaxa\\.com$", var.connector_host))
    error_message = "connector_host is a lowercase name under munaxa.com."
  }
}

variable "certificate_domains" {
  description = "Names on the environment's ACM certificate (DNS-validated; the validation records are an owner action in Cloudflare)."
  type        = list(string)
}

variable "cloudflare_front" {
  description = "Cloudflare's proxy (the orange cloud) stands in front of the ALB: the ALB then takes 80/443 only from cloudflare_ipv4_ranges (plus operator_cidrs, for an operator host left DNS-only), and the apps trust two proxy hops (Cloudflare, then the ALB) for the client address. Turn it on in the same session as the orange cloud, never before: with it on and DNS-only records, every visitor is refused. ../cloudflare-front.md."
  type        = bool
  default     = false
}

variable "cloudflare_ipv4_ranges" {
  description = "Cloudflare's published IPv4 ranges (https://www.cloudflare.com/ips/, last changed 28 Sep 2023, re-checked 14 Dec 2026). Used only with cloudflare_front. The ALB is IPv4-only, so the IPv6 ranges are not needed."
  type        = list(string)
  default = [
    "103.21.244.0/22",
    "103.22.200.0/22",
    "103.31.4.0/22",
    "104.16.0.0/13",
    "104.24.0.0/14",
    "108.162.192.0/18",
    "131.0.72.0/22",
    "141.101.64.0/18",
    "162.158.0.0/15",
    "172.64.0.0/13",
    "173.245.48.0/20",
    "188.114.96.0/20",
    "190.93.240.0/20",
    "197.234.240.0/22",
    "198.41.128.0/17",
  ]

  validation {
    condition     = length(var.cloudflare_ipv4_ranges) > 0 && alltrue([for c in var.cloudflare_ipv4_ranges : can(cidrhost(c, 0)) && !contains(["0.0.0.0/0"], c)])
    error_message = "cloudflare_ipv4_ranges are Cloudflare's CIDR ranges, never the whole internet."
  }
}

variable "operator_cidrs" {
  description = "Source ranges allowed to reach the operator host (Control ADR-0006; ../OPERATOR-ACCESS.md). The AWS-native default: the ALB forwards the operator host only from these ranges and rule 39 answers 403 to everyone else. With operator_access unset, empty refuses every request to it; with the optional operator_access set, empty takes any source and the origin checks the Access token."
  type        = list(string)
  default     = []

  validation {
    condition     = alltrue([for c in var.operator_cidrs : can(cidrhost(c, 0)) && !contains(["0.0.0.0/0", "::/0"], c)])
    error_message = "operator_cidrs are CIDR ranges, never the whole internet."
  }

  # An ALB rule takes five condition values. The Identity rule on the operator host spends one on
  # the host and one on the path, which leaves three for source ranges.
  validation {
    condition     = length(var.operator_cidrs) <= 3
    error_message = "operator_cidrs holds at most three ranges (the ALB's five condition values per rule)."
  }
}

variable "operator_access" {
  description = "OPTIONAL, not used by the Testing deployment: Cloudflare Access in front of the operator host (../cloudflare-access.md), as the team domain and the Access application's AUD tag. Public identifiers, not secrets. Control's API and portal verify the Access token with them; set, the operator host takes any source. Unset (default), operator access is AWS-native (../OPERATOR-ACCESS.md): operator_cidrs at the ALB and Identity MFA in Control."
  type = object({
    team_domain = string
    audience    = string
  })
  default = null

  validation {
    condition = var.operator_access == null ? true : (
      can(regex("^https://[a-z0-9][a-z0-9-]*\\.cloudflareaccess\\.com$", var.operator_access.team_domain)) &&
      can(regex("^[A-Za-z0-9]{32,128}$", var.operator_access.audience))
    )
    error_message = "operator_access is { team_domain = \"https://<team>.cloudflareaccess.com\", audience = \"<AUD tag>\" }."
  }

  # Without the optional Access layer, Control in production requires OPERATOR_REQUIRE_MFA=true
  # (munaxa-control config/environment.ts), and only a hardened Identity with an MFA policy ever
  # issues mfa: true. Refused here rather than at Control's startup.
  validation {
    condition = var.operator_access != null || (var.images.control_api == "" && var.images.control_portal == "") || (
      var.identity_security_config != null && try(var.identity_security_config.mfa_policy, "off") != "off"
    )
    error_message = "Without the optional operator_access, Control needs Identity MFA: identity_security_config.mfa_policy = privileged (listing the Control operator role) or all."
  }
}

# --- Images, by digest only --------------------------------------------------------------------

variable "images" {
  description = "Image references by digest from this account's ECR. An empty value leaves that service out."
  type = object({
    identity_api     = optional(string, "")
    identity_migrate = optional(string, "")
    control_api      = optional(string, "")
    control_migrate  = optional(string, "")
    control_portal   = optional(string, "")
    work_api         = optional(string, "")
    work_admin       = optional(string, "")
    work_migrate     = optional(string, "")
    # The self-service portals (work-portals.tf): munaxa-work/employee-portal, munaxa-work/manager-portal.
    work_employee_portal = optional(string, "")
    work_manager_portal  = optional(string, "")
    school_api           = optional(string, "")
    school_admin         = optional(string, "")
    school_migrate       = optional(string, "")
    docs_api             = optional(string, "") # the existing munaxa-docs/* repositories (Docs bootstrap)
    docs_web             = optional(string, "")
    docs_antivirus       = optional(string, "")
    docs_migrate         = optional(string, "") # the `migrate` target of munaxa-docs, same commit as docs_api (DC-01)
  })
  default = {}

  validation {
    condition = alltrue([
      for v in values(var.images) : v == "" || can(regex("^[0-9]{12}\\.dkr\\.ecr\\.eu-central-1\\.amazonaws\\.com/munaxa-[a-z]+/[a-z-]+@sha256:[0-9a-f]{64}$", v))
    ])
    error_message = "Every image is <account>.dkr.ecr.eu-central-1.amazonaws.com/munaxa-<product>/<name>@sha256:<64 hex>."
  }

  # The migration task runs the migration image, never the API's (which has no OpenSSL 3 schema
  # engine and would fail every run). DC-01.
  validation {
    condition     = var.images.docs_migrate == "" || can(regex("/munaxa-docs/migrate@sha256:", var.images.docs_migrate))
    error_message = "images.docs_migrate is the munaxa-docs/migrate repository, by digest."
  }

  # Withdrawn images (withdrawn-images.tf): published, still in ECR (tags are immutable), and never
  # to be pinned again. Matched by digest only, so naming another repository cannot dodge it.
  validation {
    condition = alltrue([
      for v in values(var.images) : !contains(keys(local.withdrawn_image_digests), try(regex("sha256:[0-9a-f]{64}$", v), ""))
    ])
    error_message = "An image is a withdrawn digest (withdrawn-images.tf: Control a24c568, Work b490b25, Identity 5a5994f or 5277d71, or a D-SSL OpenSSL 3.5.9 image). Release a new image, verified and scanned, and pin its digest."
  }
}

variable "valkey_image" {
  description = "Identity's cache sidecar, by digest (public.ecr.aws/docker/library/valkey@sha256:…)."
  type        = string
  default     = ""

  validation {
    # Valkey is not a Docker Official Image (Docker Hub has valkey/valkey, no library/valkey), so
    # ECR Public's docker/library mirror has no valkey repository; Valkey publishes public.ecr.aws/valkey/valkey.
    condition     = var.valkey_image == "" || can(regex("^public\\.ecr\\.aws/(docker/library/valkey|valkey/valkey)@sha256:[0-9a-f]{64}$", var.valkey_image))
    error_message = "valkey_image is public.ecr.aws/valkey/valkey@sha256:<64 hex> (or the docker/library path)."
  }

  # Production never registers a sidecar task definition, even with services off or no image:
  # task definitions are kept (skip_destroy), so a registered revision would stay a rollback target
  # that brings back one independent store per task (report 2026-11-12-identity-shared-valkey-platform-release, 01 section 6).
  validation {
    condition     = var.environment != "prod" || var.valkey_image == ""
    error_message = "Production Identity never runs a Valkey sidecar: leave valkey_image empty and use identity_cache."
  }

  # One task per sidecar store: two tasks would count rate limits, lockouts, MFA attempts and
  # replay markers in two independent stores.
  validation {
    condition     = var.valkey_image == "" || lookup(var.desired_counts, "identity", 1) <= 1
    error_message = "With the Valkey sidecar Identity runs at most one task (desired_counts.identity <= 1). Several tasks need the shared cache (identity_cache)."
  }
}

# Production Identity's shared security state: ElastiCache for Valkey, node-based, cluster mode
# disabled (identity-cache.tf; design in report 2026-11-12-identity-shared-valkey-platform-release,
# 01 sections 5 to 7). Null creates nothing. There is no TLS, encryption or public-access switch:
# those are fixed in identity-cache.tf.
#
# The AUTH token is never a variable. It is REDIS_PASSWORD of the <env>/identity bundle version
# pinned in secret_version_ids.identity, read by an ephemeral resource into the write-only
# auth_token_wo, so it is in no plan, state or log. Bump auth_token_version only to rotate it.
variable "identity_cache" {
  description = "Production only: Identity's shared ElastiCache for Valkey. node_type (cache.t4g.micro), replicas (0, or 1 for a Multi-AZ replica added in place), engine_version (8.x), auth_token_version (bump to rotate), auth_token_update_strategy (ROTATE, then SET to drop the old token). Null: no cache."
  type = object({
    node_type                  = string
    replicas                   = number
    engine_version             = string
    auth_token_version         = number
    auth_token_update_strategy = optional(string, "ROTATE")
  })
  default = null

  validation {
    condition     = var.identity_cache == null || can(regex("^cache\\.[a-z0-9]+\\.[a-z0-9]+$", var.identity_cache.node_type))
    error_message = "identity_cache.node_type is an ElastiCache node type, e.g. cache.t4g.micro."
  }

  # 0: one node (P1). 1: primary and one replica with Multi-AZ automatic failover (P2), an in-place change.
  validation {
    condition     = var.identity_cache == null || contains([0, 1], var.identity_cache.replicas)
    error_message = "identity_cache.replicas is 0 (one node) or 1 (one Multi-AZ replica)."
  }

  # The parameter group family is valkey8.
  validation {
    condition     = var.identity_cache == null || can(regex("^8\\.[0-9]+$", var.identity_cache.engine_version))
    error_message = "identity_cache.engine_version is a Valkey 8 minor version, e.g. 8.1 (the parameter group family is valkey8)."
  }

  validation {
    condition     = var.identity_cache == null || (floor(var.identity_cache.auth_token_version) == var.identity_cache.auth_token_version && var.identity_cache.auth_token_version >= 1)
    error_message = "identity_cache.auth_token_version is a whole number, 1 or more."
  }

  validation {
    condition     = var.identity_cache == null || contains(["ROTATE", "SET"], var.identity_cache.auth_token_update_strategy)
    error_message = "identity_cache.auth_token_update_strategy is ROTATE (old and new token both accepted) or SET (only the new one). DELETE would leave the cache without authentication."
  }

  # Identity's security state needs a store: the sidecar (REDIS_URL at 127.0.0.1:6379) or the
  # shared ElastiCache group (identity_cache). Without either nothing listens where REDIS_URL points.
  # (Declared here, not on valkey_image, because validations may not refer to each other in a cycle.)
  validation {
    condition     = var.valkey_image != "" || var.identity_cache != null || var.images.identity_api == "" || !var.services_enabled
    error_message = "Identity runs only with a cache: set valkey_image (Testing) or identity_cache (production) before a session with images.identity_api."
  }

  # Testing keeps its approved topology: one Identity task, one Valkey sidecar.
  validation {
    condition     = var.identity_cache == null || var.environment == "prod"
    error_message = "identity_cache is production only. Testing runs one Identity task with its Valkey sidecar (owner decision, 12 Nov 2026)."
  }

  validation {
    condition     = var.identity_cache == null || var.valkey_image == ""
    error_message = "identity_cache and valkey_image are exclusive: Identity uses one store."
  }

  # Production Identity runs several tasks, so it always uses the shared cache, whether or not
  # services are on (the task definition is the rollback target either way).
  validation {
    condition     = var.environment != "prod" || var.images.identity_api == "" || var.identity_cache != null
    error_message = "Production Identity needs the shared cache: set identity_cache before pinning images.identity_api."
  }

  # The ephemeral read of the AUTH token always names a pinned bundle version, never AWSCURRENT,
  # so what the cache gets is reviewed like every other pin.
  validation {
    condition     = var.identity_cache == null || lookup(var.secret_version_ids, "identity", "") != ""
    error_message = "identity_cache needs secret_version_ids.identity: the pinned bundle version that holds REDIS_PASSWORD (the AUTH token)."
  }
}

# --- Data --------------------------------------------------------------------------------------

variable "database_instance_class" {
  type    = string
  default = "db.t4g.micro"
}

variable "database_allocated_storage" {
  type    = number
  default = 20
}

variable "database_backup_retention_days" {
  description = "7 in Testing, 35 in Production."
  type        = number
  default     = 7
}

variable "database_deletion_protection" {
  type    = bool
  default = true
}

variable "log_retention_days" {
  description = "14 in Testing, 30 in Production."
  type        = number
  default     = 14
}

variable "secret_version_ids" {
  description = "Per-service bundle version pins (empty: the current version). Set once a bundle has its values."
  type        = map(string)
  default     = {}
}

# --- Product configuration (no secrets) --------------------------------------------------------

variable "identity_default_organisation" {
  description = "IDENTITY_DEFAULT_ORGANISATION. Not a secret."
  type        = string
  default     = ""
}

# How long a website session may go unused before Identity ends it (SESSION_IDLE_TIMEOUT, a
# platform duration such as "15m" or "1h"; Identity's default is 15 minutes). Owner decision
# 7 Dec 2026: websites sign out after 1 hour without use. Phone app sessions keep their own 8 hours
# (munaxa-identity PHONE_SESSION_IDLE_MS). Empty leaves Identity's default.
variable "identity_session_idle_timeout" {
  description = "SESSION_IDLE_TIMEOUT for Identity, e.g. 1h. Empty keeps Identity's 15 minute default."
  type        = string
  default     = ""

  validation {
    condition     = var.identity_session_idle_timeout == "" || can(regex("^([1-9][0-9]?m|[1-8]h)$", var.identity_session_idle_timeout))
    error_message = "identity_session_idle_timeout is empty or 1m-99m or 1h-8h (the platform ceiling is 8 hours)."
  }
}

variable "identity_signing_kid" {
  description = "IDENTITY_SIGNING_KID: the key id Identity signs with; products' PLATFORM_AUTH_PUBLIC_KEYS must contain it."
  type        = string
  default     = ""

  # Identity refuses to start with a key id shorter than 3 characters, and Work and Control verify
  # only key ids listed in identity_public_keys.
  validation {
    condition = var.images.identity_api == "" || !var.services_enabled || (
      length(var.identity_signing_kid) >= 3 &&
      contains([for k in try(jsondecode(var.identity_public_keys), []) : try(k.kid, "")], var.identity_signing_kid)
    )
    error_message = "A session with Identity needs identity_signing_kid (3+ characters) listed in identity_public_keys."
  }
}

# AW-01 (report 2026-11-11-cross-repository-deployment-readiness; remediation report
# 2026-11-11-identity-aw01-remediation). An Identity image built from munaxa-identity main after the
# security hardening (identity#7 to #14) refuses to start with NODE_ENV=production unless it has the
# MFA key ring, the primary key id and IDENTITY_PASSWORD_RESET=disabled. Release 5277d71 knows none
# of them. So the hardened contract is switched on together with the image, never before:
#
#   null (default)  the task definition release 5277d71 runs, byte for byte as before;
#   set             the identity bundle gains MFA_ENCRYPTION_KEYS (a secret reference, never a
#                   value), and the plain environment gains MFA_ENCRYPTION_PRIMARY_KID, MFA_POLICY,
#                   MFA_PRIVILEGED_ROLES (only with privileged) and IDENTITY_PASSWORD_RESET=disabled.
#
# Set it in the same reviewed PR that pins a hardened image, after the key has been added to the
# bundle and secret_version_ids.identity names the version that holds it.
variable "identity_security_config" {
  description = "Hardened Identity (munaxa-identity main after identity#7 to #14) only: the non-secret MFA settings. Null keeps the release 5277d71 task definition unchanged. The MFA key ring is never here; it is MFA_ENCRYPTION_KEYS in the <env>/identity bundle."
  type = object({
    mfa_primary_kid      = string
    mfa_policy           = string
    mfa_privileged_roles = optional(list(string), [])
  })
  default = null

  # Identity's own rule for a kid (packages/config/src/mfa-keys.ts): it is written into every
  # ciphertext envelope, which is '.'-separated.
  validation {
    condition     = var.identity_security_config == null || can(regex("^[A-Za-z0-9_-]{1,64}$", var.identity_security_config.mfa_primary_kid))
    error_message = "identity_security_config.mfa_primary_kid is 1-64 characters of [A-Za-z0-9_-] (Identity's rule for an MFA key id)."
  }

  # Stricter than Identity on purpose: 32 bytes encode to 43 characters of base64url (44 with
  # padding). A kid of exactly that shape is far more likely the key pasted into the wrong field,
  # and this file is in a public repository.
  validation {
    condition     = var.identity_security_config == null || !can(regex("^[A-Za-z0-9_-]{43}$", var.identity_security_config.mfa_primary_kid))
    error_message = "identity_security_config.mfa_primary_kid has the shape of an encoded 32-byte key. The kid is a short name (e.g. nonprod-2026-11); the key itself belongs only in the <env>/identity bundle."
  }

  validation {
    condition     = var.identity_security_config == null || contains(["off", "privileged", "all"], var.identity_security_config.mfa_policy)
    error_message = "identity_security_config.mfa_policy is off, privileged or all (Identity's MFA_POLICY)."
  }

  # Identity refuses privileged with no roles. Roles with off or all would be ignored by Identity
  # and read as if they enforced something, so they are refused here too.
  validation {
    condition = var.identity_security_config == null || (
      var.identity_security_config.mfa_policy == "privileged"
      ? length(var.identity_security_config.mfa_privileged_roles) > 0
      : length(var.identity_security_config.mfa_privileged_roles) == 0
    )
    error_message = "identity_security_config.mfa_privileged_roles names at least one role key with mfa_policy = privileged, and none otherwise."
  }

  # MFA_PRIVILEGED_ROLES is one comma-separated variable: a role key holding a comma or a space
  # would be split or trimmed into a different key.
  validation {
    condition = var.identity_security_config == null || alltrue([
      for r in var.identity_security_config.mfa_privileged_roles : can(regex("^[A-Za-z0-9:._-]{1,128}$", r))
    ])
    error_message = "Each identity_security_config.mfa_privileged_roles entry is an existing Identity role key: 1-128 characters, no comma or whitespace."
  }
}

# Company sign-in (munaxa-identity#32, ADR-0007; munaxa-identity docs/runbooks/sso.md). Optional:
#
#   null (default)  Identity runs with IDENTITY_SSO unset (its default, disabled: the routes 404),
#                   and the identity bundle contract is unchanged.
#   set             IDENTITY_SSO=enabled and each given client id as a plain variable; the identity
#                   bundle gains IDENTITY_SSO_MICROSOFT_CLIENT_SECRET and/or
#                   IDENTITY_SSO_GOOGLE_CLIENT_SECRET for exactly the providers given.
#
# Client ids are public (they appear in every sign-in URL); the secrets never appear here. Set it in
# the reviewed PR that pins an Identity image containing identity#32, after the owner has written the
# secret(s) into the bundle and secret_version_ids.identity names that version: ECS refuses to start
# a task whose secret names a JSON key the bundle version does not hold.
variable "identity_sso_config" {
  description = "Company sign-in (Microsoft Entra / Google) client ids, or null for off. The client secrets live only in the <env>/identity bundle."
  type = object({
    microsoft_client_id = optional(string, "")
    google_client_id    = optional(string, "")
  })
  default = null

  validation {
    condition     = var.identity_sso_config == null || try(var.identity_sso_config.microsoft_client_id != "" || var.identity_sso_config.google_client_id != "", false)
    error_message = "identity_sso_config names at least one provider's client id; use null to leave company sign-in off."
  }

  # Company sign-in exists only in images built after the hardening (identity#32 builds on #7-#14),
  # which also need the MFA contract. Release 5277d71 would ignore the variables silently.
  validation {
    condition     = var.identity_sso_config == null || var.identity_security_config != null
    error_message = "identity_sso_config needs identity_security_config: only a hardened Identity image has company sign-in."
  }

  validation {
    condition     = var.identity_sso_config == null || try(var.identity_sso_config.microsoft_client_id == "" || can(regex("^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$", var.identity_sso_config.microsoft_client_id)), false)
    error_message = "identity_sso_config.microsoft_client_id is the Entra Application (client) ID: a lower-case GUID."
  }

  validation {
    condition     = var.identity_sso_config == null || try(var.identity_sso_config.google_client_id == "" || can(regex("^[0-9]+-[a-z0-9]+\\.apps\\.googleusercontent\\.com$", var.identity_sso_config.google_client_id)), false)
    error_message = "identity_sso_config.google_client_id is a Google OAuth client id ending in .apps.googleusercontent.com."
  }
}

variable "identity_oidc_clients" {
  description = "Identity as the OpenID Connect provider for other Munaxa products (munaxa-identity ADR-0008): one entry per relying party (for example one per Docs organisation), each bound to one Identity organisation key. Empty leaves the provider off. The client secrets live only in their own secret <env>/identity-oidc-clients (IDENTITY_OIDC_CLIENT_SECRETS, data.tf), never in the identity bundle."
  type = list(object({
    client_id     = string
    organisation  = string
    redirect_uris = list(string)
  }))
  default = []

  validation {
    condition     = alltrue([for c in var.identity_oidc_clients : can(regex("^[a-z0-9][a-z0-9-]{2,63}$", c.client_id))])
    error_message = "identity_oidc_clients client_id is 3-64 characters of a-z, 0-9 and -."
  }

  validation {
    condition     = alltrue([for c in var.identity_oidc_clients : c.organisation == "*" || can(regex("^[A-Za-z0-9][A-Za-z0-9._-]{0,127}$", c.organisation))])
    error_message = "identity_oidc_clients organisation is an Identity organisation key, or * for a multi-organisation client."
  }

  # Production Identity refuses anything else at boot; refusing it here keeps a plan from shipping it.
  validation {
    condition     = alltrue([for c in var.identity_oidc_clients : length(c.redirect_uris) > 0 && alltrue([for u in c.redirect_uris : can(regex("^https://[a-z0-9.-]+(:[0-9]+)?(/[^#?\\s|;]*)?$", u))])])
    error_message = "identity_oidc_clients redirect_uris are one or more https URLs without a query, fragment, space, '|' or ';'."
  }

  validation {
    condition     = length(distinct([for c in var.identity_oidc_clients : c.client_id])) == length(var.identity_oidc_clients)
    error_message = "identity_oidc_clients lists a client_id twice."
  }

  # The provider exists only in images built after identity#33, which also need the MFA contract.
  validation {
    condition     = length(var.identity_oidc_clients) == 0 || var.identity_security_config != null
    error_message = "identity_oidc_clients needs identity_security_config: only a hardened Identity image is an OIDC provider."
  }
}

variable "docs_munaxa_sign_in" {
  description = "Docs signs in with Munaxa by configuration (munaxa-docs MUNAXA_SIGN_IN_*; owner, 1 Dec 2026: one click, no organisation to type): the Docs tenant slug and its identity_oidc_clients client. The client secret lives only in its own secret <env>/identity-oidc-client-docs (JSON key CLIENT_SECRETS, value client_id=<secret>), written inside AWS and read by Identity (IDENTITY_OIDC_CLIENT_SECRETS_EXTRA) and docs-api (MUNAXA_SIGN_IN_CLIENT_SECRETS). Null leaves it off."
  type = object({
    tenant    = string
    client_id = string
  })
  default = null

  validation {
    condition     = var.docs_munaxa_sign_in == null || can(regex("^[a-z][a-z0-9-]{0,62}$", var.docs_munaxa_sign_in.tenant))
    error_message = "docs_munaxa_sign_in.tenant is a Docs tenant slug."
  }

  # Identity's look follows a client id that starts with docs- (munaxa-identity#53).
  validation {
    condition     = var.docs_munaxa_sign_in == null || can(regex("^docs-[a-z0-9-]{1,59}$", var.docs_munaxa_sign_in.client_id))
    error_message = "docs_munaxa_sign_in.client_id starts with docs-, so Identity shows Docs' colours."
  }
  # Identity must know the client, and send people back to this Docs.
  validation {
    condition = var.docs_munaxa_sign_in == null || try(anytrue([
      for c in var.identity_oidc_clients : c.client_id == var.docs_munaxa_sign_in.client_id && c.organisation != "*" && contains(c.redirect_uris, "https://${var.hosts.docs}/auth/federation/callback")
    ]), false)
    # Bound to one organisation (review L-1): Docs does not read the token's org, so a "*" client
    # would let people of any organisation it serves into this one tenant.
    error_message = "docs_munaxa_sign_in.client_id must be an identity_oidc_clients entry bound to one organisation (not *) whose redirect_uris include https://<hosts.docs>/auth/federation/callback."
  }
}

variable "cloud_setup" {
  description = "Docs and Work make a new cloud customer by themselves from Control's New customer, like School (cloud-setup.tf; munaxa-identity#85, munaxa-work#187, munaxa-docs#203 and #204, report 2026-12-17-docs-work-cloud-setup). Each product's own Identity client serving organisation * (Identity's look follows the work- or docs- prefix). Their secrets are three secrets written inside AWS, never by Terraform (cloud-setup.tf). Null leaves it off."
  type = object({
    work_client_id = string
    docs_client_id = string
    # School's own client for the whole deployment (IDENTITY_SIGN_IN_DEPLOYMENT_CLIENT): School then
    # carries out Control's New school and deletes cancelled cloud schools in AWS (cloud-setup.tf).
    # Null leaves School as it is.
    school_client_id = optional(string)
  })
  default = null

  validation {
    condition     = var.cloud_setup == null || (can(regex("^work-[a-z0-9-]{1,59}$", var.cloud_setup.work_client_id)) && can(regex("^docs-[a-z0-9-]{1,59}$", var.cloud_setup.docs_client_id)))
    error_message = "cloud_setup.work_client_id starts with work- and cloud_setup.docs_client_id with docs-."
  }

  validation {
    condition     = try(var.cloud_setup.school_client_id, null) == null || can(regex("^school-[a-z0-9-]{1,57}$", var.cloud_setup.school_client_id))
    error_message = "cloud_setup.school_client_id starts with school-."
  }

  # School signs in through Identity with this client: its callback is on the School host, and School
  # checks Identity's id tokens with identity_public_keys; it must not also be one school's own client.
  validation {
    condition = try(var.cloud_setup.school_client_id, null) == null || try(
      length(try(jsondecode(var.identity_public_keys), [])) > 0 &&
      !contains([for c in var.identity_oidc_clients : c.client_id], var.cloud_setup.school_client_id) &&
      !contains([for s in var.school_identity_sign_in : s.client_id], var.cloud_setup.school_client_id),
    false)
    error_message = "cloud_setup.school_client_id needs identity_public_keys, and must not be in identity_oidc_clients or school_identity_sign_in."
  }

  # Identity's OIDC provider must already be on (identity_oidc_clients, which also needs the hardened
  # image) and must not know these ids for another purpose; Docs must exist to make Docs customers;
  # both clients invite the first administrator, and an invitation is an email.
  validation {
    condition = var.cloud_setup == null || try(
      length(var.identity_oidc_clients) > 0 &&
      length(setintersection([for c in var.identity_oidc_clients : c.client_id], [var.cloud_setup.work_client_id, var.cloud_setup.docs_client_id])) == 0 &&
      var.hosts.docs != null &&
      var.identity_email_config != null &&
      strcontains(var.control_licence_public_key, "BEGIN PUBLIC KEY"),
    false)
    error_message = "cloud_setup needs identity_oidc_clients (the provider on), hosts.docs, identity_email_config (the first administrator is invited by email), control_licence_public_key (Identity checks Control's approvals with it), and client ids not already in identity_oidc_clients."
  }
}

variable "identity_oidc_invite_clients" {
  description = "Clients of identity_oidc_clients that may invite people into their own organisation (POST /api/auth/oidc/accounts, munaxa-identity#38-#40): IDENTITY_OIDC_ACCOUNT_INVITES=enabled and IDENTITY_OIDC_INVITE_CLIENTS. An inviting client may share its organisation with other products' clients (ADR-0010 one account, many organisations; munaxa-identity no longer refuses it): each product still decides access by its own roles, and Docs Munaxa sign-in keeps just-in-time accounts off unless that customer turns them on. The invitation is an email, so it needs identity_email_config. Empty leaves invitations off."
  type        = list(string)
  default     = []

  validation {
    condition     = length(distinct(var.identity_oidc_invite_clients)) == length(var.identity_oidc_invite_clients)
    error_message = "identity_oidc_invite_clients lists a client twice."
  }

  # Identity refuses each of these at boot; refusing them here keeps a plan from shipping them.
  validation {
    condition     = alltrue([for id in var.identity_oidc_invite_clients : contains([for c in var.identity_oidc_clients : c.client_id], id)])
    error_message = "identity_oidc_invite_clients names a client that is not in identity_oidc_clients."
  }

  validation {
    condition     = length(var.identity_oidc_invite_clients) == 0 || var.identity_email_config != null
    error_message = "identity_oidc_invite_clients needs identity_email_config: an invitation is an email."
  }
}

variable "password_sign_in_emergency" {
  description = "Munaxa sign-in only (owner decision 26 Nov 2026): once Docs or School signs in through Munaxa Identity, staff passwords are off. True lets school and Docs organisation administrators use their password again, audited, for an Identity outage; switch it back off afterwards."
  type        = bool
  default     = false
}

variable "school_identity_sign_in" {
  description = "Sign in with Munaxa Identity for School (munaxa-school#32): one entry per school, naming its Identity client and organisation. Empty leaves it off. Each client must also be in identity_oidc_clients with the School callback; its secret lives in both the identity and school-api bundles."
  type = list(object({
    school       = string
    client_id    = string
    organisation = string
  }))
  default = []

  validation {
    condition     = alltrue([for s in var.school_identity_sign_in : can(regex("^[a-z0-9][a-z0-9-]{0,62}$", s.school))])
    error_message = "school_identity_sign_in school is a School tenant slug."
  }

  validation {
    condition     = length(distinct([for s in var.school_identity_sign_in : s.school])) == length(var.school_identity_sign_in)
    error_message = "school_identity_sign_in lists a school twice."
  }

  # The pairing is only real when Identity has the same client, bound to the same organisation,
  # with School's callback registered: otherwise every sign-in would fail at Identity.
  validation {
    condition = alltrue([
      for s in var.school_identity_sign_in : anytrue([
        for c in var.identity_oidc_clients :
        c.client_id == s.client_id && c.organisation == s.organisation && contains(c.redirect_uris, "https://${var.hosts.school}/api/v1/auth/identity/callback")
      ])
    ])
    error_message = "Each school_identity_sign_in client must be in identity_oidc_clients with the same organisation and https://<hosts.school>/api/v1/auth/identity/callback."
  }

  validation {
    condition     = length(var.school_identity_sign_in) == 0 || length(try(jsondecode(var.identity_public_keys), [])) > 0
    error_message = "school_identity_sign_in needs identity_public_keys: School verifies Identity's id tokens with them."
  }
}

variable "school_app_sign_in" {
  description = "Where School's staff apps (Munaxa Teacher, Munaxa Driver) return after Sign in with Munaxa (IDENTITY_APP_REDIRECT_URI, munaxa-school#48). Empty: the apps cannot sign in with Munaxa. Production takes only https links the app has verified; test_schemes = true accepts app schemes such as com.munaxa.driver://signed-in for test builds, Testing only."
  type = object({
    returns      = list(string)
    test_schemes = optional(bool, false)
  })
  default = { returns = [] }

  validation {
    condition     = length(var.school_app_sign_in.returns) <= 8 && length(distinct(var.school_app_sign_in.returns)) == length(var.school_app_sign_in.returns)
    error_message = "school_app_sign_in lists at most 8 return addresses, each once."
  }

  validation {
    condition = alltrue([
      for r in var.school_app_sign_in.returns :
      can(regex("^https://[^?#\\s,]+$", r)) || (var.school_app_sign_in.test_schemes && can(regex("^[a-z][a-z0-9+.-]*\\.[a-z0-9+.-]+://[^?#\\s,]+$", r)))
    ])
    error_message = "Each school_app_sign_in return is an https link (or, with test_schemes, an app scheme like com.munaxa.driver://signed-in), without query or fragment."
  }

  validation {
    condition     = length(var.school_app_sign_in.returns) == 0 || length(var.school_identity_sign_in) > 0
    error_message = "school_app_sign_in needs school_identity_sign_in: the apps sign in through Identity."
  }

  validation {
    condition     = var.environment != "prod" || !var.school_app_sign_in.test_schemes
    error_message = "school_app_sign_in.test_schemes is for Testing only: production apps return through verified https links."
  }
}

variable "identity_public_keys" {
  description = "Identity's public signing keys as JSON [{kid, publicKey}], for Work (PLATFORM_AUTH_PUBLIC_KEYS) and Control (OPERATOR_AUTH_PUBLIC_KEYS). Public."
  type        = string
  default     = "[]"

  validation {
    condition     = can(jsondecode(var.identity_public_keys)) && !strcontains(var.identity_public_keys, "PRIVATE KEY")
    error_message = "identity_public_keys is a JSON array of public keys. A private key is refused."
  }

  # Work refuses to start unless PLATFORM_AUTH_PUBLIC_KEYS holds at least one key.
  validation {
    condition     = var.images.work_api == "" || !var.services_enabled || length(try(jsondecode(var.identity_public_keys), [])) > 0
    error_message = "A session with work_api needs identity_public_keys (Work's PLATFORM_AUTH_PUBLIC_KEYS)."
  }
}

variable "control_operator_organisation_id" {
  description = "OPERATOR_ORGANISATION_ID: the Identity organisation Munaxa Group staff belong to."
  type        = string
  default     = ""
}

variable "control_operator_subjects" {
  description = "OPERATOR_SUBJECT_ALLOWLIST (Control ADR-0006): the Identity subjects allowed to operate Control. Required for any session that runs control-api (Control also requires it in production without Cloudflare Access)."
  type        = list(string)
  default     = []
}

variable "control_licence_kid" {
  description = "LICENCE_SIGNING_KID for the KMS licence key (Control ADR-0008, proposed)."
  type        = string
  default     = ""
}

variable "control_licence_public_key" {
  description = "LICENCE_SIGNING_PUBLIC_KEY: the KMS key's public half, SPKI PEM. Public. Empty until the key exists and its public half is read."
  type        = string
  default     = ""

  validation {
    condition     = !strcontains(var.control_licence_public_key, "PRIVATE KEY")
    error_message = "control_licence_public_key holds a private key. Only the public half belongs here."
  }

  # control-api refuses to start without a licence key, its kid, the operator organisation, a
  # subject allow-list (while MFA is off) and Identity's public keys. Step one is a services-off
  # apply with the Control images set, which creates the KMS key whose public half goes here; the
  # first session runs control-api at desired count 0 until Identity has issued the operator ids.
  validation {
    condition = var.images.control_api == "" || !var.services_enabled || lookup(var.desired_counts, "control-api", 1) == 0 || (
      strcontains(var.control_licence_public_key, "BEGIN PUBLIC KEY") &&
      var.control_licence_kid != "" &&
      var.control_operator_organisation_id != "" &&
      length(var.control_operator_subjects) > 0 &&
      length(try(jsondecode(var.identity_public_keys), [])) > 0
    )
    error_message = "A session with control_api needs control_licence_public_key, control_licence_kid, control_operator_organisation_id, control_operator_subjects and identity_public_keys (README G7, two-step Control bring-up)."
  }
}

variable "postgres_image" {
  description = "PostgreSQL 16 client for the db-admin task, by digest (public.ecr.aws/docker/library/postgres@sha256:…)."
  type        = string
  default     = ""

  validation {
    condition     = var.postgres_image == "" || can(regex("^public\\.ecr\\.aws/docker/library/postgres@sha256:[0-9a-f]{64}$", var.postgres_image))
    error_message = "postgres_image is public.ecr.aws/docker/library/postgres@sha256:<64 hex>."
  }
}

variable "db_bootstrap_products" {
  description = "Products whose databases and roles the db-admin task creates; a product is listed once both its bundles hold their URLs."
  type        = list(string)
  default     = []

  validation {
    condition     = alltrue([for p in var.db_bootstrap_products : contains(["identity", "control", "work", "school"], p)])
    error_message = "db_bootstrap_products names identity, control, work or school."
  }
}

# --- Docs (docs.tf) ----------------------------------------------------------------------------

variable "docs_redis_image" {
  description = "The Docs API's Redis sidecar, by digest (public.ecr.aws/docker/library/redis@sha256:…), as Docs Production runs it."
  type        = string
  default     = ""

  validation {
    condition     = var.docs_redis_image == "" || can(regex("^public\\.ecr\\.aws/docker/library/redis@sha256:[0-9a-f]{64}$", var.docs_redis_image))
    error_message = "docs_redis_image is public.ecr.aws/docker/library/redis@sha256:<64 hex>."
  }
}

variable "docs_tenant" {
  description = "The one Docs tenant of this environment (database per tenant, Docs ADR-0015): docs-db-admin creates its database, docs-provision its first administrator."
  type = object({
    slug     = string
    name     = string
    database = string
  })
  default = {
    slug     = "munaxa-internal"
    name     = "Munaxa Internal"
    database = "edms_munaxa_internal"
  }

  validation {
    condition     = can(regex("^[a-z][a-z0-9-]{1,40}$", var.docs_tenant.slug)) && can(regex("^edms_[a-z0-9_]{1,50}$", var.docs_tenant.database))
    error_message = "docs_tenant.slug is lowercase letters, digits and hyphens; docs_tenant.database is edms_<lowercase letters, digits, underscores>."
  }
}

variable "docs_mail_from_address" {
  type    = string
  default = "docs@notify.munaxa.com"
}

variable "docs_company_mail" {
  description = "Docs Company email (munaxa-docs Settings > Company email, owner 20 Dec 2026): a company admin sends Docs notifications from its own server. Non-null turns it on: docs-api gets MAIL_SETTINGS_SEALING_KEY (and, with microsoft_client_id, Sign in with Microsoft) from <env>/docs-company-mail, written by scripts/aws/owner/docs-testing-secrets.sh company-mail BEFORE this apply, and outbound 587/465. Google stays off until Google verifies the app. Null leaves it off."
  type = object({
    # The Entra app registration's Application (client) ID: public, not a secret.
    microsoft_client_id = optional(string)
  })
  default = null

  validation {
    condition     = var.docs_company_mail == null || try(var.docs_company_mail.microsoft_client_id == null || can(regex("^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$", var.docs_company_mail.microsoft_client_id)), false)
    error_message = "docs_company_mail.microsoft_client_id is the Entra Application (client) ID, a lowercase GUID."
  }
}

variable "docs_outbound_http_allowlist_extra" {
  description = "Hosts the Docs API may call besides Control (OUTBOUND_HTTP_ALLOWLIST), lowercase, optionally with a leading dot."
  type        = list(string)
  default     = []

  validation {
    condition     = alltrue([for h in var.docs_outbound_http_allowlist_extra : can(regex("^\\.?([a-z0-9]([a-z0-9-]*[a-z0-9])?\\.)+[a-z]{2,}$", h))])
    error_message = "Each entry is a lowercase hostname, optionally with a leading dot."
  }
}

variable "identity_operator_organisation" {
  description = "The Identity organisation Munaxa Group operators belong to, created by the identity-bootstrap task."
  type = object({
    slug = string
    name = string
  })
  default = {
    slug = "munaxa-group"
    name = "Munaxa Group"
  }
}

variable "session_backstop_schedule" {
  description = "Nonprod only: when EventBridge Scheduler stops the database and scales every service to 0 (backstop.tf), in UTC. Empty turns the backstop off."
  type        = string
  # Off by default (owner decision D-4 = B, phase 7): G3 kept its 64 creates, and the backstop is a
  # separate apply after G3; envs/nonprod.tfvars sets "cron(0 21 * * ? *)" (nonprod readiness
  # phase, 6 Nov 2026). The first Testing session waits for its first verified run.
  default = ""

  validation {
    condition     = var.session_backstop_schedule == "" || can(regex("^(cron|rate)\\(.+\\)$", var.session_backstop_schedule))
    error_message = "An EventBridge Scheduler cron() or rate() expression, or empty."
  }
}

variable "identity_probe_source" {
  description = "The reviewed Identity session probe (identity-probe.tf): a munaxa-platform commit and the SHA-256 of infra/aws/stack/supporting/identity-session-probe.mjs at it. Empty: no probe task definition."
  type = object({
    commit = string
    sha256 = string
  })
  default = { commit = "", sha256 = "" }

  validation {
    condition = (
      (var.identity_probe_source.commit == "" && var.identity_probe_source.sha256 == "") ||
      (can(regex("^[0-9a-f]{40}$", var.identity_probe_source.commit)) && can(regex("^[0-9a-f]{64}$", var.identity_probe_source.sha256)))
    )
    error_message = "identity_probe_source is both empty, or a full 40-character lowercase commit and a 64-character lowercase SHA-256."
  }
}

variable "identity_probe_account" {
  description = "Which account the Identity session probe signs in with (identity-probe.tf): throwaway (a synthetic account the loader creates, 28 checks) or operator (the identity-bootstrap credential, 15 checks)."
  type        = string
  # Stage E blocker BE-4 (report 2026-11-14-identity-stage-e-blockers-remediation, file 04): the
  # operator account is not signed in to during Stage E. The probe has no task definition until
  # identity_probe_source is pinned, so this default changes no plan on main.
  default = "throwaway"

  validation {
    condition     = contains(["throwaway", "operator"], var.identity_probe_account)
    error_message = "identity_probe_account is throwaway or operator."
  }
}

variable "session_cleanup_enabled" {
  description = "Nonprod only: the independent Testing session cleanup (session-cleanup.tf). Needs the backstop (session_backstop_schedule) and the bootstrap testing_session_cleanup apply first."
  type        = bool
  # Off by default: merging session-cleanup.tf changes no plan (the session workflow refuses any
  # change beyond the session switches, so an unapplied resource would stop every scheduled `down`).
  # Enabling it is its own configuration PR and owner-approved apply (Stage B, report
  # 2026-11-14-identity-stage-e-blockers-remediation, file 02).
  default = false

  validation {
    condition     = !var.session_cleanup_enabled || (var.environment == "nonprod" && var.session_backstop_schedule != "")
    error_message = "The session cleanup exists only in nonprod, and needs the backstop (its scheduler role)."
  }
}

variable "session_cleanup_schedule" {
  description = "Nonprod only: when the daily session cleanup run R starts (session-cleanup.tf), in UTC. After the 21:00 UTC backstop."
  type        = string
  default     = "cron(5 21 * * ? *)"

  validation {
    condition     = can(regex("^cron\\(.+\\)$", var.session_cleanup_schedule))
    error_message = "An EventBridge Scheduler cron() expression."
  }
}

variable "rds_restart_stop_enabled" {
  description = "Nonprod only: stop the database a fixed time after RDS auto-starts it (rds-restart-stop.tf). Needs the session cleanup (its P/S schedule names and alarm topic) and a bootstrap change first. Off by default."
  type        = bool
  default     = false

  validation {
    condition     = !var.rds_restart_stop_enabled || (var.environment == "nonprod" && var.session_cleanup_enabled)
    error_message = "The RDS restart stop exists only in nonprod, and needs the session cleanup (session_cleanup_enabled)."
  }
}

variable "control_credential_delivery" {
  description = "Licence credentials Control writes into AWS itself (control-credential-delivery.tf): product API service (docs-api, work-api, school-api) => the name of its deployment in Control (Deployments page), e.g. { school-api = \"school-nonprod\" }. Each listed service gets its own secret <env>/<service>-control-token, which Control may only add versions to and the service reads CONTROL_PLANE_TOKEN from (its bundle key is then unused). Empty keeps copy-and-paste: the token is shown once in the portal."
  type        = map(string)
  default     = {}

  validation {
    condition     = alltrue([for service in keys(var.control_credential_delivery) : contains(["docs-api", "work-api", "school-api"], service)])
    error_message = "control_credential_delivery keys are docs-api, work-api or school-api."
  }

  # Control's own rule for deployment names (catalogue.controller.ts).
  validation {
    condition     = alltrue([for name in values(var.control_credential_delivery) : can(regex("^[a-z0-9][a-z0-9-]{1,62}$", name))])
    error_message = "control_credential_delivery values are Control deployment names: lowercase letters, digits and hyphens."
  }

  validation {
    condition     = length(distinct(values(var.control_credential_delivery))) == length(var.control_credential_delivery)
    error_message = "control_credential_delivery names each Control deployment once."
  }
}

variable "school_push_notifications" {
  description = "Munaxa School phone notifications through Firebase Cloud Messaging (school-push.tf). True reads FCM_SERVICE_ACCOUNT_JSON from the school-api bundle, which must already hold it."
  type        = bool
  default     = false
}

variable "school_bus_directions" {
  description = "Road directions in the School Driver app through Amazon Location Service routes (school-bus-directions.tf). True sets BUS_DIRECTIONS=1 on school-api and allows geo-routes:CalculateRoutes on its task role."
  type        = bool
  default     = false
}

variable "school_bus_route_planner" {
  description = "Draw best route in the School office through Amazon Location Service (school-bus-route-planner.tf). True sets BUS_ROUTE_PLANNER=1 on school-api and allows geo-routes:OptimizeWaypoints on its task role."
  type        = bool
  default     = false
}

variable "work_push_notifications" {
  description = "Munaxa Work push notifications through Firebase Cloud Messaging (munaxa-work ADR-0089, work-push.tf). True sets NOTIFICATIONS_PUSH_TRANSPORT=fcm on work-api and reads FCM_SERVICE_ACCOUNT_JSON from the work-api bundle, which must already hold it."
  type        = bool
  default     = false
}
