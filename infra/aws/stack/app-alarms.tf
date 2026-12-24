# Warnings when a site is down, answers with errors, or the database is filling up (owner 24 Dec
# 2026). Alarms publish to their own topic; the email subscription is an operator action, never an
# address in this public repository. Missing data never alarms, so a stopped Testing database is
# quiet. The site and edge alarms need the ALB, so they exist only while the edge is up and never in
# on-demand Testing (backstop.tf): there the ALB comes and goes with each session, and the session
# role that runs up and down may not write alarms. Testing gets the two database alarms.
#
# | Alarm                    | Metric                                   | Fires when                      |
# | ------------------------ | ---------------------------------------- | ------------------------------- |
# | <service>-down           | AWS/ApplicationELB HealthyHostCount      | no healthy task for 3 minutes   |
# | <service>-errors         | AWS/ApplicationELB HTTPCode_Target_5XX   | more than 10 in 5 minutes       |
# | edge-errors              | AWS/ApplicationELB HTTPCode_ELB_5XX      | more than 10 in 5 minutes       |
# | database-storage-low     | AWS/RDS FreeStorageSpace                 | under 20 % of the disk          |
# | database-cpu-high        | AWS/RDS CPUUtilization                   | above 80 % for 15 minutes       |

variable "app_alarms" {
  description = "Create the site and database alarms in app-alarms.tf and their alerts topic."
  type        = bool
  default     = false
}

# Alarm notifications only (alarm names and states). Unencrypted, like the session cleanup alerts:
# an SSE topic would need the data key policy to admit CloudWatch for no confidential content.
resource "aws_sns_topic" "app_alerts" {
  count = var.app_alarms ? 1 : 0

  name = "${local.prefix}-app-alerts"
}

resource "aws_sns_topic_policy" "app_alerts" {
  count = var.app_alarms ? 1 : 0

  arn = aws_sns_topic.app_alerts[0].arn
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid       = "CloudWatchAlarmsOfThisAccount"
        Effect    = "Allow"
        Principal = { Service = "cloudwatch.amazonaws.com" }
        Action    = "sns:Publish"
        Resource  = aws_sns_topic.app_alerts[0].arn
        Condition = {
          StringEquals = { "aws:SourceAccount" = var.account_id }
          ArnLike      = { "aws:SourceArn" = "arn:aws:cloudwatch:${var.region}:${var.account_id}:alarm:${local.prefix}-*" }
        }
      },
      {
        Sid       = "TlsOnly"
        Effect    = "Deny"
        Principal = "*"
        Action    = ["sns:Publish", "sns:Subscribe"]
        Resource  = aws_sns_topic.app_alerts[0].arn
        Condition = { Bool = { "aws:SecureTransport" = "false" } }
      },
    ]
  })
}

locals {
  # Every routed web service and its target group (null while the edge is down).
  site_alarms_on = var.app_alarms && var.edge_enabled && !local.backstop_enabled
  alarmed_sites = local.site_alarms_on ? {
    for name, suffix in merge(
      { for m in module.identity : "identity" => m.target_group_arn_suffix },
      { for m in module.control_api : "control-api" => m.target_group_arn_suffix },
      { for m in module.control_portal : "control-portal" => m.target_group_arn_suffix },
      { for m in module.work_api : "work-api" => m.target_group_arn_suffix },
      { for m in module.work_admin : "work-admin" => m.target_group_arn_suffix },
      { for k, m in module.work_portal : "work-${k}" => m.target_group_arn_suffix },
      { for m in module.school_api : "school-api" => m.target_group_arn_suffix },
      { for m in module.school_admin : "school-admin" => m.target_group_arn_suffix },
      { for m in module.docs_api : "docs-api" => m.target_group_arn_suffix },
      { for m in module.docs_web : "docs-web" => m.target_group_arn_suffix },
    ) : name => suffix
  } : {}

  site_alarms = merge([for name, suffix in local.alarmed_sites : {
    "${name}-down" = {
      target_group = suffix, metric = "HealthyHostCount", statistic = "Minimum", period = 60, periods = 3
      threshold    = 1, comparison = "LessThanThreshold"
      text         = "${name} has had no healthy task for 3 minutes: the site is down."
    }
    "${name}-errors" = {
      target_group = suffix, metric = "HTTPCode_Target_5XX_Count", statistic = "Sum", period = 300, periods = 1
      threshold    = 10, comparison = "GreaterThanThreshold"
      text         = "${name} answered more than 10 server errors (5xx) in 5 minutes."
    }
  }]...)

  # Alert when less than a fifth of the database disk is free.
  database_free_storage_threshold = floor(var.database_allocated_storage * 1024 * 1024 * 1024 * 0.2)
}

resource "aws_cloudwatch_metric_alarm" "site" {
  for_each = local.site_alarms

  alarm_name          = "${local.prefix}-${each.key}"
  alarm_description   = each.value.text
  namespace           = "AWS/ApplicationELB"
  metric_name         = each.value.metric
  dimensions          = { LoadBalancer = aws_lb.main[0].arn_suffix, TargetGroup = each.value.target_group }
  statistic           = each.value.statistic
  period              = each.value.period
  evaluation_periods  = each.value.periods
  threshold           = each.value.threshold
  comparison_operator = each.value.comparison
  treat_missing_data  = "notBreaching"
  alarm_actions       = [aws_sns_topic.app_alerts[0].arn]
  ok_actions          = [aws_sns_topic.app_alerts[0].arn]
}

resource "aws_cloudwatch_metric_alarm" "edge_errors" {
  count = local.site_alarms_on ? 1 : 0

  alarm_name          = "${local.prefix}-edge-errors"
  alarm_description   = "The load balancer itself answered more than 10 server errors (502, 503, 504) in 5 minutes: a service is missing or not answering."
  namespace           = "AWS/ApplicationELB"
  metric_name         = "HTTPCode_ELB_5XX_Count"
  dimensions          = { LoadBalancer = aws_lb.main[0].arn_suffix }
  statistic           = "Sum"
  period              = 300
  evaluation_periods  = 1
  threshold           = 10
  comparison_operator = "GreaterThanThreshold"
  treat_missing_data  = "notBreaching"
  alarm_actions       = [aws_sns_topic.app_alerts[0].arn]
  ok_actions          = [aws_sns_topic.app_alerts[0].arn]
}

resource "aws_cloudwatch_metric_alarm" "database_storage_low" {
  count = var.app_alarms ? 1 : 0

  alarm_name          = "${local.prefix}-database-storage-low"
  alarm_description   = "Less than 20 % of the database disk is free. Raise database_allocated_storage before it fills."
  namespace           = "AWS/RDS"
  metric_name         = "FreeStorageSpace"
  dimensions          = { DBInstanceIdentifier = aws_db_instance.main.identifier }
  statistic           = "Minimum"
  period              = 300
  evaluation_periods  = 1
  threshold           = local.database_free_storage_threshold
  comparison_operator = "LessThanThreshold"
  treat_missing_data  = "notBreaching"
  alarm_actions       = [aws_sns_topic.app_alerts[0].arn]
  ok_actions          = [aws_sns_topic.app_alerts[0].arn]
}

resource "aws_cloudwatch_metric_alarm" "database_cpu_high" {
  count = var.app_alarms ? 1 : 0

  alarm_name          = "${local.prefix}-database-cpu-high"
  alarm_description   = "Database CPU above 80 % for 15 minutes. The database is too small for the load."
  namespace           = "AWS/RDS"
  metric_name         = "CPUUtilization"
  dimensions          = { DBInstanceIdentifier = aws_db_instance.main.identifier }
  statistic           = "Average"
  period              = 300
  evaluation_periods  = 3
  threshold           = 80
  comparison_operator = "GreaterThanThreshold"
  treat_missing_data  = "notBreaching"
  alarm_actions       = [aws_sns_topic.app_alerts[0].arn]
  ok_actions          = [aws_sns_topic.app_alerts[0].arn]
}
