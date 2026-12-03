# Testing's stable ALB name (edge.tf edge_dns_name; report 2026-12-03-testing-continuous-deployment):
# a persistent public zone, and its apex an alias of the ALB only while the edge is on. Plan only,
# mocked AWS provider, no credentials, no AWS call.
#
#   terraform init -backend=false && terraform test -filter=tests/edge-dns.tftest.hcl

mock_provider "aws" {
  # Policy documents are rendered by the provider; the mock returns a fixed, valid one.
  mock_data "aws_iam_policy_document" {
    defaults = {
      json = "{\"Version\":\"2012-10-17\",\"Statement\":[{\"Effect\":\"Allow\",\"Action\":\"sts:AssumeRole\",\"Principal\":{\"Service\":\"ecs-tasks.amazonaws.com\"}}]}"
    }
  }
  # The key policy names the control-api task role; give it an ARN at plan time.
  override_resource {
    target          = module.control_api[0].aws_iam_role.task[0]
    override_during = plan
    values          = { arn = "arn:aws:iam::229251310592:role/munaxa-shared/munaxa-test-control-api-task" }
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
    operator    = "operator-test.munaxa.com"
    work        = "work.test.munaxa.com"
    school      = "school.test.munaxa.com"
  }
  certificate_domains = ["*.test.munaxa.com"]
  edge_dns_name       = "testing-edge.munaxa.com"
}

run "between_sessions_the_zone_stays_and_no_record_exists" {
  command = plan

  variables {
    edge_enabled = false
  }

  assert {
    condition     = length(aws_route53_zone.edge) == 1 && aws_route53_zone.edge[0].name == "testing-edge.munaxa.com"
    error_message = "The stable name's zone is persistent."
  }

  assert {
    condition     = length(aws_route53_record.edge) == 0
    error_message = "Between sessions there is no ALB, so no record."
  }
}

run "during_a_session_the_name_is_an_alias_of_the_alb" {
  command = plan

  variables {
    edge_enabled = true
  }

  assert {
    condition     = length(aws_route53_record.edge) == 1 && aws_route53_record.edge[0].type == "A" && aws_route53_record.edge[0].name == "testing-edge.munaxa.com"
    error_message = "During a session the stable name is one A record."
  }

  assert {
    condition     = length(aws_route53_record.edge[0].alias) == 1 && aws_route53_record.edge[0].alias[0].evaluate_target_health == false
    error_message = "The record is an alias (of the ALB)."
  }
}

run "no_name_no_zone" {
  command = plan

  variables {
    edge_dns_name = ""
    edge_enabled  = true
  }

  assert {
    condition     = length(aws_route53_zone.edge) == 0 && length(aws_route53_record.edge) == 0
    error_message = "Without edge_dns_name nothing is created."
  }
}

run "production_never_has_the_testing_name" {
  command = plan

  variables {
    environment = "prod"
  }

  expect_failures = [var.edge_dns_name]
}

run "only_one_label_under_munaxa_com" {
  command = plan

  variables {
    edge_dns_name = "testing-edge.example.com"
  }

  expect_failures = [var.edge_dns_name]
}
