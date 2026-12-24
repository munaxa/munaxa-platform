output "security_group_id" {
  value = aws_security_group.this.id
}

output "task_definition_arn" {
  value = aws_ecs_task_definition.this.arn
}

output "task_role_arn" {
  value = var.task_role_policy_json == null ? null : aws_iam_role.task[0].arn
}

output "execution_role_arn" {
  value = aws_iam_role.execution.arn
}

output "service_name" {
  value = var.create_service ? aws_ecs_service.this[0].name : null
}

output "listener_rule_paths" {
  description = "Path patterns per listener rule priority (for plan tests)."
  value       = { for k, r in local.route_map : k => r.paths }
}

output "listener_rule_methods" {
  description = "HTTP methods per listener rule priority, empty for any method (for plan tests)."
  value       = { for k, r in local.route_map : k => r.methods }
}

output "listener_rule_hosts" {
  description = "Host names per listener rule priority, read from the rendered rules' host_header conditions (for plan tests)."
  value = {
    for k, rule in aws_lb_listener_rule.this : k => sort(flatten([
      for c in rule.condition : [for h in c.host_header : tolist(h.values)]
    ]))
  }
}

output "listener_rule_priorities" {
  description = "Priorities of the listener rules this plan creates: none without a service or an edge (for plan tests)."
  value       = sort(keys(aws_lb_listener_rule.this))
}

output "task_definition_container_definitions" {
  description = "The rendered container definitions (for plan tests). Names and secret ARNs only; never a secret value."
  value       = aws_ecs_task_definition.this.container_definitions
}

output "execution_role_grants" {
  description = "What the execution role's policy names (for plan tests): its one ECR repository, its one log group and its one secret bundle (null without one). The policy JSON itself is rendered by the provider."
  value = {
    image_repository_arn = local.image_repository_arn
    log_group            = aws_cloudwatch_log_group.this.name
    secret_arn           = local.reads_secret ? var.secret_arn : null
  }
}

output "execution_role_secret_arns" {
  description = "Every secret ARN the execution role may read (for plan tests): the bundle when a bundle key is used, and each extra_secrets ARN."
  value       = local.secret_arns
}

output "service_deployment" {
  description = "The ECS service's deployment settings, desired count and security groups (for plan tests). Null without a service."
  value = var.create_service ? {
    minimum_healthy_percent = aws_ecs_service.this[0].deployment_minimum_healthy_percent
    maximum_percent         = aws_ecs_service.this[0].deployment_maximum_percent
    circuit_breaker         = aws_ecs_service.this[0].deployment_circuit_breaker[0].enable
    circuit_rollback        = aws_ecs_service.this[0].deployment_circuit_breaker[0].rollback
    desired_count           = aws_ecs_service.this[0].desired_count
    security_groups         = aws_ecs_service.this[0].network_configuration[0].security_groups
  } : null
}

output "task_definition_size" {
  description = "The task's cpu, memory and runtime platform (for plan tests: the Stage E manifest pins them)."
  value = {
    cpu                     = aws_ecs_task_definition.this.cpu
    memory                  = aws_ecs_task_definition.this.memory
    cpu_architecture        = var.cpu_architecture
    operating_system_family = "LINUX"
  }
}

output "task_role_policy_json" {
  description = "The task role's policy as given (for plan tests); null without a task role."
  value       = var.task_role_policy_json
}

output "internet_egress_ports" {
  description = "Extra internet egress rules besides 443, by port (Docs Company email: 587 and 465)."
  value       = { for port, rule in aws_vpc_security_group_egress_rule.internet : port => rule.cidr_ipv4 }
}

output "target_group_arn_suffix" {
  description = "The ALB target group's ARN suffix, for CloudWatch alarms. Null when the service is not routed or the edge is down."
  value       = var.create_service && var.routed ? aws_lb_target_group.this[0].arn_suffix : null
}
