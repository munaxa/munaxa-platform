output "state_bucket" {
  value = aws_s3_bucket.state.bucket
}

output "deployer_role_arns" {
  description = "AWS_DEPLOYER_ROLE_ARN: nonprod as the repository variable (aws-nonprod), prod for aws-prod. aws-nonprod-session uses session_deployer_role_arns."
  value       = { for k, r in aws_iam_role.deployer : k => r.arn }
}

output "ci_role_arns" {
  description = "AWS_CI_ROLE_ARN, an environment variable of each munaxa-platform GitHub environment, as for deployer_role_arns."
  value       = { for k, r in aws_iam_role.ci : k => r.arn }
}

output "image_publisher_role_arns" {
  description = "Each product repository's variable AWS_IMAGE_PUBLISHER_ROLE_ARN."
  value       = { for k, r in aws_iam_role.publisher : k => r.arn }
}

output "ecr_repositories" {
  value = { for k, r in aws_ecr_repository.image : k => r.repository_url }
}

output "workload_boundary_arn" {
  description = "The nonprod workload boundary (the name stack/ uses). See workload_boundary_arns."
  value       = aws_iam_policy.workload_boundary["nonprod"].arn
}

output "workload_boundary_arns" {
  description = "Each environment's workload boundary (finding H-1)."
  value       = { for k, p in aws_iam_policy.workload_boundary : k => p.arn }
}

output "session_ci_role_arns" {
  description = "AWS_CI_ROLE_ARN as an environment variable of aws-nonprod-session (overrides the repository variable; finding H-3)."
  value       = { for k, r in aws_iam_role.ci_session : k => r.arn }
}

output "session_deployer_role_arns" {
  description = "AWS_DEPLOYER_ROLE_ARN as an environment variable of aws-nonprod-session."
  value       = { for k, r in aws_iam_role.deployer_session : k => r.arn }
}

output "maps" {
  description = "Munaxa's own map (maps.tf): the publisher role for the maps-publish environment's AWS_MAPS_PUBLISHER_ROLE_ARN and MAPS_BUCKET variables, the distribution name for the maps_host CNAME, and the certificate's DNS validation record."
  value = var.maps_enabled ? {
    bucket              = aws_s3_bucket.maps[0].bucket
    publisher_role_arn  = aws_iam_role.maps_publisher[0].arn
    distribution_id     = aws_cloudfront_distribution.maps[0].id
    distribution_domain = aws_cloudfront_distribution.maps[0].domain_name
    host                = var.maps_host
    host_enabled        = var.maps_host_enabled
    certificate_status  = aws_acm_certificate.maps[0].status
    certificate_dns_records = [
      for o in aws_acm_certificate.maps[0].domain_validation_options : {
        name  = o.resource_record_name
        type  = o.resource_record_type
        value = o.resource_record_value
      }
    ]
  } : null
}
