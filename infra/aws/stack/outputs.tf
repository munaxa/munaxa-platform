output "alb_dns_name" {
  description = "The CNAME target for every host in Cloudflare (owner action). Null while the edge is off."
  value       = var.edge_enabled ? aws_lb.main[0].dns_name : null
}

output "certificate_validation_records" {
  description = "DNS records to add in Cloudflare (DNS only, not proxied) so ACM issues and renews the certificate."
  value = [for o in aws_acm_certificate.main.domain_validation_options : {
    name  = o.resource_record_name
    type  = o.resource_record_type
    value = o.resource_record_value
  }]
}

output "hosts" {
  value = var.hosts
}

output "database_endpoint" {
  description = "Private address of the shared PostgreSQL instance; the services' URLs use it."
  value       = aws_db_instance.main.address
}

output "secret_bundles" {
  description = "Bundle names to fill, by service. Keys are listed in data.tf."
  value       = { for k, v in aws_secretsmanager_secret.service : k => v.name }
}

output "file_buckets" {
  description = "Object storage per product (storage.tf)."
  value       = { for k, b in aws_s3_bucket.files : k => b.bucket }
}

output "control_licence_key_arn" {
  description = "Read its public half with `aws kms get-public-key` for control_licence_public_key."
  value       = length(aws_kms_key.licence) > 0 ? aws_kms_key.licence[0].arn : null
}

output "cluster_name" {
  value = aws_ecs_cluster.main.name
}

output "run_task_network" {
  description = "Network settings for `aws ecs run-task` (db-admin and migrations)."
  value = {
    subnets             = [for s in aws_subnet.public : s.id]
    db_admin_group      = aws_security_group.db_admin.id
    migrate_groups      = merge({ for k, m in module.migrate : k => m.security_group_id }, length(module.control_migrate) > 0 ? { control = module.control_migrate[0].security_group_id } : {})
    db_admin_definition = length(aws_ecs_task_definition.db_admin) > 0 ? aws_ecs_task_definition.db_admin[0].family : null
    # Docs, in this order: docs-db-admin with db_admin_group; docs-migrate with docs_migrate_group
    # (exit code 0 required, DC-01); docs-provision with docs_api_group.
    docs_db_admin_definition  = length(aws_ecs_task_definition.docs_db_admin) > 0 ? aws_ecs_task_definition.docs_db_admin[0].family : null
    docs_migrate_definition   = length(module.docs_migrate) > 0 ? "${local.prefix}-docs-migrate" : null
    docs_migrate_group        = length(module.docs_migrate) > 0 ? module.docs_migrate[0].security_group_id : null
    docs_provision_definition = length(aws_ecs_task_definition.docs_provision) > 0 ? aws_ecs_task_definition.docs_provision[0].family : null
    docs_api_group            = length(module.docs_api) > 0 ? module.docs_api[0].security_group_id : null
    # identity-bootstrap runs with db_admin_group, after identity-migrate.
    identity_bootstrap_definition = length(aws_ecs_task_definition.identity_bootstrap) > 0 ? aws_ecs_task_definition.identity_bootstrap[0].family : null
    # school-provision runs with db_admin_group, after school-migrate.
    school_provision_definition = length(aws_ecs_task_definition.school_provision) > 0 ? aws_ecs_task_definition.school_provision[0].family : null
    # identity-probe runs with identity_group (identity-probe.tf), assignPublicIp ENABLED.
    identity_probe_definition = length(aws_ecs_task_definition.identity_probe) > 0 ? aws_ecs_task_definition.identity_probe[0].family : null
    identity_group            = length(module.identity) > 0 ? module.identity[0].security_group_id : null
    # Work demo starter data (work-demo.tf): work-demo-account with db_admin_group, then
    # work-demo-loader with work_api_group.
    work_demo_account_definition = length(aws_ecs_task_definition.work_demo_account) > 0 ? aws_ecs_task_definition.work_demo_account[0].family : null
    work_demo_loader_definition  = length(aws_ecs_task_definition.work_demo_loader) > 0 ? aws_ecs_task_definition.work_demo_loader[0].family : null
    work_api_group               = length(module.work_api) > 0 ? module.work_api[0].security_group_id : null
  }
}

output "identity_cache" {
  description = "Production Identity's shared cache (identity-cache.tf): the primary endpoint for REDIS_URL (rediss://:<token>@<endpoint>:6379) and the ops topic to subscribe to. Not secrets. Null without identity_cache."
  value = length(aws_elasticache_replication_group.identity) == 0 ? null : {
    primary_endpoint = aws_elasticache_replication_group.identity[0].primary_endpoint_address
    port             = aws_elasticache_replication_group.identity[0].port
    ops_topic_arn    = aws_sns_topic.ops[0].arn
  }
}

output "edge_dns" {
  description = "Testing's stable ALB name and the four name servers Cloudflare delegates it to (one NS record each, once)."
  value = length(aws_route53_zone.edge) > 0 ? {
    name         = var.edge_dns_name
    name_servers = aws_route53_zone.edge[0].name_servers
  } : null
}
