# The environment edge: one internet-facing ALB, HTTPS only, host-based rules per service
# (shared AWS hosting ADR §1). Cloudflare stays the DNS provider; every host is a CNAME there to
# this ALB, which is an owner action. Nothing here changes DNS. With cloudflare_front the hosts are
# proxied by Cloudflare (orange cloud) and the ALB takes connections from Cloudflare only
# (../cloudflare-front.md).
#
# The certificate is requested in the persistent layer (no charge) so its DNS validation records
# can be added in Cloudflare once and keep it renewing. The ALB, its listeners and the operator
# restriction exist only while edge_enabled: Testing turns it off between sessions, which removes
# the ALB-hour charge and its two public IPv4 addresses.
#
# Listener rule priorities (lower wins):
#
# | Priority | Host        | Condition                          | Action                          |
# | -------- | ----------- | ---------------------------------- | ------------------------------- |
# | 10       | control_api | /api/v1/admin/*                    | 403 (the admin API is private)  |
# | 20       | control_api | /api/v1/products/*, /licensing/*,  | Control API                     |
# |          |             | /health/* (case-sensitive allow)   |                                 |
# | 21       | control_api | —                                  | 403 (anything else, any case)   |
# | 30       | operator    | /api/auth/*; Access or source IPs  | Identity                        |
# | 31       | operator    | Access or source IPs               | Control portal                  |
# | 39       | operator    | —                                  | 403 (Control ADR-0006)          |
# | 40       | identity    | —                                  | Identity                        |
# | 46       | work        | /me, /me/*                         | Work employee portal            |
# | 47       | work        | /team, /team/*                     | Work manager portal             |
# | 48       | connector   | POST /api/v1/connector/*           | Work API (fingerprint connector)|
# | 49       | work        | GET /health/ready (exact)          | Work API (readiness probe)      |
# | 50-52    | work        | /api/auth/*, /api/v1/*, rest       | Identity, Work API, Work admin  |
# | 60-61    | school      | /api/v1/*, rest                    | School API, School admin        |
# | 70-71    | docs        | /api/v1/preview/stream*, rest      | Docs API, Docs web              |
# | default  | any other   | —                                  | 404                             |

resource "aws_acm_certificate" "main" {
  domain_name               = var.certificate_domains[0]
  subject_alternative_names = slice(var.certificate_domains, 1, length(var.certificate_domains))
  validation_method         = "DNS"

  lifecycle {
    create_before_destroy = true
  }
}

resource "aws_security_group" "alb" {
  name        = "${local.prefix}-alb"
  description = "The shared ALB: 80 and 443 from the internet; to tasks on their ports only"
  vpc_id      = aws_vpc.main.id
  tags        = { Name = "${local.prefix}-alb" }
}

locals {
  # Who may open a connection to the ALB. The whole internet, unless Cloudflare's proxy is in
  # front (cloudflare_front): then only Cloudflare's ranges, plus the operator ranges so an
  # operator host left DNS-only still reaches its source-IP rules (30, 31). With the proxy on,
  # nobody can reach the ALB around Cloudflare's shield.
  alb_sources = var.cloudflare_front ? distinct(concat(var.cloudflare_ipv4_ranges, var.operator_cidrs)) : ["0.0.0.0/0"]
  # Keys "80" and "443" for the open default, so turning the flag off again restores exactly the
  # two rules that existed before it.
  alb_ingress = merge([
    for port in ["80", "443"] : {
      for cidr in local.alb_sources : (cidr == "0.0.0.0/0" ? port : "${port} ${cidr}") => { port = port, cidr = cidr }
    }
  ]...)
  # The proxies between a visitor and a task, for the apps' TRUST_PROXY_HOPS: the ALB, and
  # Cloudflare too when it fronts it. Too few and every visitor shares Cloudflare's address in the
  # per-IP limiters; too many and a visitor can pick their own address with X-Forwarded-For.
  proxy_hops = var.cloudflare_front ? "2" : "1"
}

resource "aws_vpc_security_group_ingress_rule" "alb" {
  for_each = local.alb_ingress

  security_group_id = aws_security_group.alb.id
  description       = "HTTP${each.value.port == "443" ? "S" : " (redirected)"} from ${each.value.cidr == "0.0.0.0/0" ? "the internet" : "Cloudflare or an operator range"}"
  ip_protocol       = "tcp"
  from_port         = tonumber(each.value.port)
  to_port           = tonumber(each.value.port)
  cidr_ipv4         = each.value.cidr
}

# The ALB reaches each task group on its own port only.
resource "aws_vpc_security_group_egress_rule" "alb_to_service" {
  for_each = local.routed_ports

  security_group_id            = aws_security_group.alb.id
  description                  = "To ${each.key}"
  ip_protocol                  = "tcp"
  from_port                    = each.value.port
  to_port                      = each.value.port
  referenced_security_group_id = each.value.security_group_id
}

resource "aws_lb" "main" {
  count = var.edge_enabled ? 1 : 0

  name                       = local.prefix
  internal                   = false
  load_balancer_type         = "application"
  security_groups            = [aws_security_group.alb.id]
  subnets                    = [for s in aws_subnet.public : s.id]
  drop_invalid_header_fields = true
  idle_timeout               = 120 # Docs preview streams (as Docs Production)
  # Production keeps deletion protection; Testing deletes the ALB at every session end.
  enable_deletion_protection = var.environment == "prod"
}

resource "aws_acm_certificate_validation" "main" {
  count = var.edge_enabled ? 1 : 0

  certificate_arn = aws_acm_certificate.main.arn
}

resource "aws_lb_listener" "http" {
  count = var.edge_enabled ? 1 : 0

  load_balancer_arn = aws_lb.main[0].arn
  port              = 80
  protocol          = "HTTP"

  default_action {
    type = "redirect"
    redirect {
      port        = "443"
      protocol    = "HTTPS"
      status_code = "HTTP_301"
    }
  }
}

resource "aws_lb_listener" "https" {
  count = var.edge_enabled ? 1 : 0

  load_balancer_arn = aws_lb.main[0].arn
  port              = 443
  protocol          = "HTTPS"
  ssl_policy        = "ELBSecurityPolicy-TLS13-1-2-2021-06"
  certificate_arn   = aws_acm_certificate_validation.main[0].certificate_arn

  default_action {
    type = "fixed-response"
    fixed_response {
      content_type = "text/plain"
      message_body = "Not found"
      status_code  = "404"
    }
  }
}

resource "aws_lb_listener_rule" "control_admin_refused" {
  count = var.edge_enabled ? 1 : 0

  listener_arn = aws_lb_listener.https[0].arn
  priority     = 10

  action {
    type = "fixed-response"
    fixed_response {
      content_type = "text/plain"
      message_body = "Forbidden"
      status_code  = "403"
    }
  }

  condition {
    host_header {
      values = [var.hosts.control_api]
    }
  }
  condition {
    path_pattern {
      values = ["/api/v1/admin/*"]
    }
  }
}

# Everything on the Control API host that rule 20 does not forward, whatever its case.
resource "aws_lb_listener_rule" "control_api_refused" {
  count = var.edge_enabled ? 1 : 0

  listener_arn = aws_lb_listener.https[0].arn
  priority     = 21

  action {
    type = "fixed-response"
    fixed_response {
      content_type = "text/plain"
      message_body = "Forbidden"
      status_code  = "403"
    }
  }

  condition {
    host_header {
      values = [var.hosts.control_api]
    }
  }
}

resource "aws_lb_listener_rule" "operator_refused" {
  count = var.edge_enabled ? 1 : 0

  listener_arn = aws_lb_listener.https[0].arn
  priority     = 39

  action {
    type = "fixed-response"
    fixed_response {
      content_type = "text/plain"
      message_body = "Forbidden"
      status_code  = "403"
    }
  }

  condition {
    host_header {
      values = [var.hosts.operator]
    }
  }
}

# A stable name for the Testing ALB (continuous deployment, report 2026-12-03-testing-continuous-
# deployment). The ALB is deleted at every session end and gets a new DNS name at every start, so the
# owner used to change six Cloudflare CNAMEs each time. Instead, a public Route 53 zone of one name
# (edge_dns_name, e.g. testing-edge.munaxa.com) is delegated once from Cloudflare (its NS records),
# the six CNAMEs point at that name once, and while edge_enabled the zone apex is an alias of the
# current ALB. The zone is persistent (US$0.50 a month); the record exists only during a session, so
# between sessions the name does not resolve, as the hosts did not before. The session deployer may
# change records of this one name only (bootstrap iam_testing_cd.tf).
resource "aws_route53_zone" "edge" {
  count = var.edge_dns_name != "" ? 1 : 0

  name    = var.edge_dns_name
  comment = "Testing ALB stable name (munaxa-platform infra/aws/stack edge.tf)"

  # Review M-2: deleting the zone while Cloudflare still delegates the name to its name servers would
  # leave a dangling delegation that someone else could claim (a new Route 53 zone of the same name
  # can land on the same servers). Remove the four NS records in Cloudflare first, then this line.
  lifecycle {
    prevent_destroy = true
  }
}

resource "aws_route53_record" "edge" {
  count = var.edge_dns_name != "" && var.edge_enabled ? 1 : 0

  zone_id = aws_route53_zone.edge[0].zone_id
  name    = var.edge_dns_name
  type    = "A"

  alias {
    name                   = aws_lb.main[0].dns_name
    zone_id                = aws_lb.main[0].zone_id
    evaluate_target_health = false
  }
}
