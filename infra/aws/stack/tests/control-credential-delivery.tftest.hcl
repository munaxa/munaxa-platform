# Licence credentials delivered by Control (control-credential-delivery.tf): Control writes each
# listed product's credential into that product's own <env>/<service>-control-token secret, may
# only add versions to exactly those secrets, and the product reads CONTROL_PLANE_TOKEN from there,
# unpinned. Applied runs against a mocked AWS provider (no credentials, no AWS call). Digests, ARNs
# and deployment names are PLACEHOLDERS.
#
#   terraform init -backend=false && terraform test -filter=tests/control-credential-delivery.tftest.hcl

mock_provider "aws" {
  mock_data "aws_iam_policy_document" {
    defaults = {
      json = "{\"Version\":\"2012-10-17\",\"Statement\":[{\"Effect\":\"Allow\",\"Action\":\"sts:AssumeRole\",\"Principal\":{\"Service\":\"ecs-tasks.amazonaws.com\"}}]}"
    }
  }
  mock_resource "aws_secretsmanager_secret" {
    defaults = { arn = "arn:aws:secretsmanager:eu-central-1:229251310592:secret:munaxa-nonprod/mock-AbCdEf" }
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

# Off (production, and nonprod until the owner says yes): nothing new, and every product still
# reads CONTROL_PLANE_TOKEN from its bundle.
run "off_by_default_changes_nothing" {
  command = apply

  assert {
    condition     = length(aws_secretsmanager_secret.control_token) == 0
    error_message = "Without control_credential_delivery there is no token secret."
  }
  assert {
    condition     = !strcontains(module.control_api[0].task_definition_container_definitions, "CONTROL_CREDENTIAL_DELIVERY")
    error_message = "Without control_credential_delivery Control's environment is unchanged."
  }
  assert {
    condition     = !strcontains(jsonencode(module.control_api[0].execution_role_secret_arns), "control-token")
    error_message = "Control reads no token secret."
  }
  assert {
    condition = alltrue([
      strcontains(module.work_api[0].task_definition_container_definitions, "${aws_secretsmanager_secret.service["work-api"].arn}:CONTROL_PLANE_TOKEN::"),
      strcontains(module.school_api[0].task_definition_container_definitions, "${aws_secretsmanager_secret.service["school-api"].arn}:CONTROL_PLANE_TOKEN::"),
      strcontains(module.docs_api[0].task_definition_container_definitions, "${aws_secretsmanager_secret.service["docs-api"].arn}:CONTROL_PLANE_TOKEN::"),
    ])
    error_message = "Without delivery each product reads CONTROL_PLANE_TOKEN from its bundle, as before."
  }
}

run "delivery_creates_one_secret_per_product_and_wires_both_sides" {
  command = apply

  variables {
    control_credential_delivery = { docs-api = "docs-nonprod", work-api = "work-nonprod", school-api = "school-nonprod" }
  }

  assert {
    condition = (
      aws_secretsmanager_secret.control_token["docs-api"].name == "munaxa-nonprod/docs-api-control-token" &&
      aws_secretsmanager_secret.control_token["work-api"].name == "munaxa-nonprod/work-api-control-token" &&
      aws_secretsmanager_secret.control_token["school-api"].name == "munaxa-nonprod/school-api-control-token" &&
      alltrue([for s in aws_secretsmanager_secret.control_token : s.kms_key_id == aws_kms_key.data.arn && s.recovery_window_in_days == 30])
    )
    error_message = "Each listed product gets <env>/<service>-control-token under the data key."
  }

  # Control: the deployment => secret map, exactly.
  assert {
    condition = jsondecode([for e in jsondecode(module.control_api[0].task_definition_container_definitions)[0].environment : e.value if e.name == "CONTROL_CREDENTIAL_DELIVERY"][0]) == [
      { deployment = "docs-nonprod", product = "docs", secretArn = "arn:aws:secretsmanager:eu-central-1:229251310592:secret:munaxa-nonprod/docs-api-control-token-DoCs01" },
      { deployment = "school-nonprod", product = "school", secretArn = "arn:aws:secretsmanager:eu-central-1:229251310592:secret:munaxa-nonprod/school-api-control-token-ScHo01" },
      { deployment = "work-nonprod", product = "work", secretArn = "arn:aws:secretsmanager:eu-central-1:229251310592:secret:munaxa-nonprod/work-api-control-token-WoRk01" },
    ]
    error_message = "Control's CONTROL_CREDENTIAL_DELIVERY names each deployment, its product and its token secret's full ARN."
  }

  # Control's task role: write-only, these secrets only.
  assert {
    condition = (
      [for s in jsondecode(module.control_api[0].task_role_policy_json).Statement : s.Action] == [["kms:Sign"], ["secretsmanager:PutSecretValue"], ["kms:GenerateDataKey"]] &&
      toset(jsondecode(module.control_api[0].task_role_policy_json).Statement[1].Resource) == toset([for s in aws_secretsmanager_secret.control_token : s.arn]) &&
      toset(jsondecode(module.control_api[0].task_role_policy_json).Statement[2].Condition.StringEquals["kms:EncryptionContext:SecretARN"]) == toset([for s in aws_secretsmanager_secret.control_token : s.arn]) &&
      jsondecode(module.control_api[0].task_role_policy_json).Statement[2].Condition.StringEquals["kms:ViaService"] == "secretsmanager.eu-central-1.amazonaws.com" &&
      jsondecode(module.control_api[0].task_role_policy_json).Statement[2].Resource == [aws_kms_key.data.arn]
    )
    error_message = "Control may sign licences, add versions to the three token secrets, and have Secrets Manager encrypt them; nothing else."
  }
  assert {
    condition     = !strcontains(module.control_api[0].task_role_policy_json, "GetSecretValue") && !strcontains(module.control_api[0].task_role_policy_json, "kms:Decrypt") && !strcontains(module.control_api[0].task_role_policy_json, aws_secretsmanager_secret.service["work-api"].arn)
    error_message = "Control can never read a token back, nor touch a bundle."
  }

  # Products: CONTROL_PLANE_TOKEN from the token secret, current version, and from nowhere else.
  assert {
    condition = alltrue([
      for pair in [
        [module.work_api[0].task_definition_container_definitions, aws_secretsmanager_secret.control_token["work-api"].arn, aws_secretsmanager_secret.service["work-api"].arn],
        [module.school_api[0].task_definition_container_definitions, aws_secretsmanager_secret.control_token["school-api"].arn, aws_secretsmanager_secret.service["school-api"].arn],
        [module.docs_api[0].task_definition_container_definitions, aws_secretsmanager_secret.control_token["docs-api"].arn, aws_secretsmanager_secret.service["docs-api"].arn],
        [aws_ecs_task_definition.docs_provision[0].container_definitions, aws_secretsmanager_secret.control_token["docs-api"].arn, aws_secretsmanager_secret.service["docs-api"].arn],
      ] : strcontains(pair[0], "\"${pair[1]}:CONTROL_PLANE_TOKEN::\"") && !strcontains(pair[0], "${pair[2]}:CONTROL_PLANE_TOKEN:") && length(regexall("\"CONTROL_PLANE_TOKEN\"", pair[0])) == 1
    ])
    error_message = "Work, School, Docs and docs-provision read CONTROL_PLANE_TOKEN once, from their own token secret's current version."
  }
  assert {
    condition = (
      contains(module.work_api[0].execution_role_secret_arns, aws_secretsmanager_secret.control_token["work-api"].arn) &&
      contains(module.school_api[0].execution_role_secret_arns, aws_secretsmanager_secret.control_token["school-api"].arn) &&
      contains(module.docs_api[0].execution_role_secret_arns, aws_secretsmanager_secret.control_token["docs-api"].arn) &&
      !contains(module.work_api[0].execution_role_secret_arns, aws_secretsmanager_secret.control_token["school-api"].arn) &&
      strcontains(aws_iam_role_policy.docs_provision_execution[0].policy, aws_secretsmanager_secret.control_token["docs-api"].arn)
    )
    error_message = "Each product's execution role may read its own token secret, and no other product's."
  }
}

# A listed product that is not deployed in this environment gets nothing, and Control is not told.
run "an_undeployed_product_gets_no_secret" {
  command = apply

  variables {
    control_credential_delivery = { school-api = "school-nonprod", work-api = "work-nonprod" }
    images = {
      control_api = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-control/api@sha256:1111111111111111111111111111111111111111111111111111111111111111"
      work_api    = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-work/api@sha256:aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"
    }
  }

  assert {
    condition     = keys(aws_secretsmanager_secret.control_token) == ["work-api"] && !strcontains(module.control_api[0].task_definition_container_definitions, "school-nonprod")
    error_message = "Only deployed products get a token secret and a Control target."
  }
}

run "refuses_an_unknown_service" {
  command = plan

  variables {
    control_credential_delivery = { identity = "identity-nonprod" }
  }
  expect_failures = [var.control_credential_delivery]
}

run "refuses_one_deployment_for_two_products" {
  command = plan

  variables {
    control_credential_delivery = { work-api = "shared", school-api = "shared" }
  }
  expect_failures = [var.control_credential_delivery]
}
