# --- Work self-service portals ------------------------------------------------------------------
#
# The employee portal (/me) and the line-manager portal (/team), munaxa-work#66. Each is a Next.js
# app with a basePath, served on the Work host beside the admin. They have to be on that host:
# Identity's session cookie is __Host-mx_session, host-only, so a portal on its own host name would
# see no session at all.
#
# Code only. Each service exists only when its image digest is set (images.work_employee_portal,
# images.work_manager_portal), which needs ECR repositories that the bootstrap creates
# (munaxa-work/employee-portal, munaxa-work/manager-portal) and a publish run. Until then this file
# adds nothing to any plan: no service, no rule, and no change to the backstop schedules or the
# session cleanup, which take a portal's name only once its image is set (backstop.tf,
# session-cleanup.tf).
#
# Like the admin, a portal holds no database connection and no secret: it forwards the reader's
# own session to the Work API over the private name, and the API decides what that reader may see
# (leave.read-own, leave.read-team; "me" and "my team" are resolved on the server).
#
# Rules 46 and 47 sit before the Work API's (49, 51) and the admin's catch-all (52). Each matches
# its basePath exactly and everything under it, so /media or /teams stay with the admin.

locals {
  work_portals = {
    work-employee-portal = {
      image    = var.images.work_employee_portal
      port     = 3002
      priority = 46
      paths    = ["/me", "/me/*"]
    }
    work-manager-portal = {
      image    = var.images.work_manager_portal
      port     = 3003
      priority = 47
      paths    = ["/team", "/team/*"]
    }
  }
  work_portals_defined = { for name, portal in local.work_portals : name => portal if portal.image != "" }
}

module "work_portal" {
  source   = "../modules/service"
  for_each = local.work_portals_defined

  prefix                = local.common.prefix
  region                = local.common.region
  account_id            = var.account_id
  cluster_arn           = local.common.cluster_arn
  vpc_id                = local.common.vpc_id
  subnet_ids            = local.common.subnet_ids
  alb_security_group_id = local.common.alb_security_group_id
  admit_alb             = true
  log_retention_days    = local.common.log_retention_days

  name                     = each.key
  image                    = each.value.image
  port                     = each.value.port
  readonly_root_filesystem = false # Next.js writes its cache
  environment = {
    NODE_ENV             = "production"
    PORT                 = tostring(each.value.port)
    WORK_API_URL         = "http://work-api.${aws_service_discovery_private_dns_namespace.main.name}:3000"
    PLATFORM_SIGN_IN_URL = "${local.https.work}/api/auth/login"
    # Every redirect the portal builds starts here, not from Host or the protocol (review L5).
    WORK_PUBLIC_ORIGIN = local.https.work
  }

  create_service    = local.running
  desired_count     = lookup(var.desired_counts, each.key, 1)
  routed            = local.routed
  listener_arn      = local.listener
  health_check_path = each.value.paths[0]
  routes            = [{ priority = each.value.priority, hosts = [var.hosts.work], paths = each.value.paths }]
  egress_to         = local.defined.work_api ? { work-api = { port = 3000, security_group_id = module.work_api[0].security_group_id } } : {}
}
