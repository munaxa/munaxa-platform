# Warnings when a site is down, answers with errors, or the database fills up (owner 24 Dec 2026,
# app-alarms.tf). Applied runs against a mocked AWS provider (no credentials, no AWS call). Digests
# and ARNs are PLACEHOLDERS.
#
#   terraform init -backend=false && terraform test -filter=tests/app-alarms.tftest.hcl

mock_provider "aws" {
  mock_data "aws_iam_policy_document" {
    defaults = {
      json = "{\"Version\":\"2012-10-17\",\"Statement\":[{\"Effect\":\"Allow\",\"Action\":\"sts:AssumeRole\",\"Principal\":{\"Service\":\"ecs-tasks.amazonaws.com\"}}]}"
    }
  }
  mock_resource "aws_secretsmanager_secret" {
    defaults = { arn = "arn:aws:secretsmanager:eu-central-1:229251310592:secret:munaxa-nonprod/mock-AbCdEf" }
  }
  mock_resource "aws_acm_certificate" {
    defaults = { arn = "arn:aws:acm:eu-central-1:229251310592:certificate/00000000-0000-4000-8000-00000000000b" }
  }
  mock_resource "aws_acm_certificate_validation" {
    defaults = { certificate_arn = "arn:aws:acm:eu-central-1:229251310592:certificate/00000000-0000-4000-8000-00000000000b" }
  }
  mock_resource "aws_lb" {
    defaults = { arn = "arn:aws:elasticloadbalancing:eu-central-1:229251310592:loadbalancer/app/munaxa-nonprod/0123456789abcdef", arn_suffix = "app/munaxa-nonprod/0123456789abcdef" }
  }
  mock_resource "aws_lb_listener" {
    defaults = { arn = "arn:aws:elasticloadbalancing:eu-central-1:229251310592:listener/app/munaxa-nonprod/0123456789abcdef/0123456789abcdef" }
  }
  mock_resource "aws_lb_target_group" {
    defaults = { arn = "arn:aws:elasticloadbalancing:eu-central-1:229251310592:targetgroup/munaxa-nonprod-mock/0123456789abcdef", arn_suffix = "targetgroup/munaxa-nonprod-mock/0123456789abcdef" }
  }
  mock_resource "aws_sns_topic" {
    defaults = { arn = "arn:aws:sns:eu-central-1:229251310592:munaxa-nonprod-app-alerts" }
  }
  mock_resource "aws_kms_key" {
    defaults = { arn = "arn:aws:kms:eu-central-1:229251310592:key/00000000-0000-0000-0000-00000000da7a" }
  }
  mock_resource "aws_iam_role" {
    defaults = { arn = "arn:aws:iam::229251310592:role/munaxa-shared/mock" }
  }
  mock_resource "aws_cloudwatch_log_group" {
    defaults = { arn = "arn:aws:logs:eu-central-1:229251310592:log-group:/munaxa/nonprod/mock" }
  }
  override_resource {
    target = aws_secretsmanager_secret.control_token["docs-api"]
    values = { arn = "arn:aws:secretsmanager:eu-central-1:229251310592:secret:munaxa-nonprod/docs-api-control-token-DoCs01" }
  }
  override_resource {
    target = aws_secretsmanager_secret.control_token["work-api"]
    values = { arn = "arn:aws:secretsmanager:eu-central-1:229251310592:secret:munaxa-nonprod/work-api-control-token-WoRk01" }
  }
  override_resource {
    target = aws_secretsmanager_secret.control_token["school-api"]
    values = { arn = "arn:aws:secretsmanager:eu-central-1:229251310592:secret:munaxa-nonprod/school-api-control-token-ScHo01" }
  }
  override_resource {
    target = aws_db_instance.main
    values = {
      address            = "munaxa-test-pg.example.eu-central-1.rds.amazonaws.com"
      port               = 5432
      master_user_secret = [{ secret_arn = "arn:aws:secretsmanager:eu-central-1:229251310592:secret:rds!db-mock", kms_key_id = "mock", secret_status = "active" }]
    }
  }
}

# The ephemeral read of the Identity cache's AUTH token (identity-cache.tf). Terraform's provider
# mocks reject ephemeral resources, so its provider alias is a real provider that cannot reach AWS
# (fake keys, no account lookup, every endpoint used by the module on 127.0.0.1), and the module is
# replaced, so it never opens the secret. The value is a public placeholder, never a real token.
provider "aws" {
  alias                       = "ephemeral_secrets"
  region                      = "eu-central-1"
  access_key                  = "mock-access-key"
  secret_key                  = "mock-secret-key"
  skip_credentials_validation = true
  skip_requesting_account_id  = true
  skip_metadata_api_check     = true
  skip_region_validation      = true
  endpoints {
    secretsmanager = "http://127.0.0.1:9"
    sts            = "http://127.0.0.1:9"
    iam            = "http://127.0.0.1:9"
  }
}

override_module {
  target  = module.identity_cache_auth
  outputs = { value = "mock-placeholder-not-a-token-0123456789" }
}

variables {
  environment = "nonprod"
  account_id  = "229251310592"
  vpc_cidr    = "10.130.0.0/16"
  hosts = {
    identity    = "id.test.munaxa.com"
    control_api = "control-api.test.munaxa.com"
    operator    = "operator.test.munaxa.com"
    work        = "work.test.munaxa.com"
    school      = "school.test.munaxa.com"
    docs        = "docs.test.munaxa.com"
  }
  certificate_domains = ["*.test.munaxa.com"]
  postgres_image      = "public.ecr.aws/docker/library/postgres@sha256:2222222222222222222222222222222222222222222222222222222222222222"
  docs_redis_image    = "public.ecr.aws/docker/library/redis@sha256:3333333333333333333333333333333333333333333333333333333333333333"

  # Public test values: the keys are syntactically PEM only, never used to verify anything here.
  identity_signing_kid             = "identity-test-2026-11"
  identity_public_keys             = "[{\"kid\":\"identity-test-2026-11\",\"publicKey\":\"-----BEGIN PUBLIC KEY-----\\ntest\\n-----END PUBLIC KEY-----\"}]"
  identity_security_config         = { mfa_primary_kid = "mfa-test-2026-11", mfa_policy = "privileged", mfa_privileged_roles = ["control-operator-admin"] }
  control_licence_kid              = "control-test-2026-11"
  control_licence_public_key       = "-----BEGIN PUBLIC KEY-----\ntest\n-----END PUBLIC KEY-----"
  control_operator_organisation_id = "00000000-0000-0000-0000-000000000001"
  control_operator_subjects        = ["00000000-0000-0000-0000-000000000002"]

  services_enabled = false
  edge_enabled     = false
  images = {
    control_api    = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-control/api@sha256:1111111111111111111111111111111111111111111111111111111111111111"
    work_api       = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-work/api@sha256:aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"
    school_api     = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-school/api@sha256:bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb"
    docs_api       = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-docs/api@sha256:4444444444444444444444444444444444444444444444444444444444444444"
    docs_web       = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-docs/web@sha256:5555555555555555555555555555555555555555555555555555555555555555"
    docs_antivirus = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-docs/antivirus@sha256:6666666666666666666666666666666666666666666666666666666666666666"
    docs_migrate   = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-docs/migrate@sha256:7777777777777777777777777777777777777777777777777777777777777777"
  }
}

run "no_alarms_unless_asked" {
  command = apply

  assert {
    condition     = length(aws_sns_topic.app_alerts) == 0 && length(aws_cloudwatch_metric_alarm.site) == 0 && length(aws_cloudwatch_metric_alarm.database_storage_low) == 0
    error_message = "Without app_alarms nothing is created."
  }
}

run "every_site_and_the_database_are_watched" {
  command = plan

  variables {
    app_alarms       = true
    services_enabled = true
    edge_enabled     = true
  }

  assert {
    condition = alltrue([for name in ["control-api", "work-api", "school-api", "docs-api", "docs-web"] :
      contains(keys(aws_cloudwatch_metric_alarm.site), "${name}-down") && contains(keys(aws_cloudwatch_metric_alarm.site), "${name}-errors")
    ])
    error_message = "Each site with an image has a down alarm and an errors alarm."
  }
  assert {
    condition     = alltrue([for a in aws_cloudwatch_metric_alarm.site : a.treat_missing_data == "notBreaching" && length(a.alarm_actions) == 1])
    error_message = "Site alarms tell the alerts topic, and missing data never alarms."
  }
  assert {
    condition     = aws_sns_topic.app_alerts[0].name == "munaxa-nonprod-app-alerts"
    error_message = "One alerts topic for this environment."
  }
  assert {
    condition     = aws_cloudwatch_metric_alarm.site["work-api-down"].comparison_operator == "LessThanThreshold" && aws_cloudwatch_metric_alarm.site["work-api-down"].threshold == 1
    error_message = "A site is down when it has no healthy task."
  }
  assert {
    condition     = length(aws_cloudwatch_metric_alarm.edge_errors) == 1
    error_message = "The load balancer's own errors are watched."
  }
  assert {
    condition     = aws_cloudwatch_metric_alarm.database_storage_low[0].threshold == floor(20 * 1024 * 1024 * 1024 * 0.2) && aws_cloudwatch_metric_alarm.database_storage_low[0].comparison_operator == "LessThanThreshold"
    error_message = "The database alarm fires under a fifth of the disk free."
  }
}

run "on_demand_testing_gets_the_database_alarms_only" {
  command = plan

  variables {
    app_alarms                = true
    services_enabled          = true
    edge_enabled              = true
    session_backstop_schedule = "cron(0 21 * * ? *)"
  }

  assert {
    condition     = length(aws_cloudwatch_metric_alarm.site) == 0 && length(aws_cloudwatch_metric_alarm.edge_errors) == 0
    error_message = "The session role cannot write alarms, so the ALB alarms stay out of on-demand Testing."
  }
  assert {
    condition     = length(aws_cloudwatch_metric_alarm.database_storage_low) == 1 && length(aws_cloudwatch_metric_alarm.database_cpu_high) == 1
    error_message = "Testing keeps the database alarms."
  }
}
