# Docs signs in with Munaxa by configuration (docs_munaxa_sign_in; munaxa-docs MUNAXA_SIGN_IN_*,
# owner 1 Dec 2026: one click, no organisation to type). Plan-only, mocked AWS provider.
#
#   terraform init -backend=false && terraform test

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
    operator    = "operator.test.munaxa.com"
    work        = "work.test.munaxa.com"
    school      = "school.test.munaxa.com"
  }
  certificate_domains = ["*.test.munaxa.com"]

  # What a session that runs Identity, Work and Control needs (variables.tf validations). Public
  # test values: the keys are syntactically PEM only, never used to verify anything here.
  valkey_image                     = "public.ecr.aws/valkey/valkey@sha256:5555555555555555555555555555555555555555555555555555555555555555"
  identity_signing_kid             = "identity-test-2026-11"
  identity_public_keys             = "[{\"kid\":\"identity-test-2026-11\",\"publicKey\":\"-----BEGIN PUBLIC KEY-----\\ntest\\n-----END PUBLIC KEY-----\"}]"
  control_licence_kid              = "control-test-2026-11"
  control_licence_public_key       = "-----BEGIN PUBLIC KEY-----\ntest\n-----END PUBLIC KEY-----"
  control_operator_organisation_id = "00000000-0000-0000-0000-000000000001"
  control_operator_subjects        = ["00000000-0000-0000-0000-000000000002"]
}

run "docs_munaxa_sign_in_wires_both_services_to_one_secret" {
  command = plan

  override_resource {
    target          = aws_secretsmanager_secret.service["identity"]
    override_during = plan
    values          = { arn = "arn:aws:secretsmanager:eu-central-1:229251310592:secret:munaxa-nonprod/identity-AbCdEf" }
  }
  override_resource {
    target          = aws_secretsmanager_secret.service["docs-api"]
    override_during = plan
    values          = { arn = "arn:aws:secretsmanager:eu-central-1:229251310592:secret:munaxa-nonprod/docs-api-GhIjKl" }
  }
  override_data {
    target = data.aws_secretsmanager_secret.identity_oidc_clients[0]
    values = { arn = "arn:aws:secretsmanager:eu-central-1:229251310592:secret:munaxa-nonprod/identity-oidc-clients-GhIjKl" }
  }
  override_data {
    target = data.aws_secretsmanager_secret.identity_oidc_client_docs[0]
    values = { arn = "arn:aws:secretsmanager:eu-central-1:229251310592:secret:munaxa-nonprod/identity-oidc-client-docs-MnOpQr" }
  }

  variables {
    hosts = {
      identity    = "id.test.munaxa.com"
      control_api = "control-api.test.munaxa.com"
      operator    = "operator.test.munaxa.com"
      work        = "work.test.munaxa.com"
      school      = "school.test.munaxa.com"
      docs        = "docs.test.munaxa.com"
    }
    db_bootstrap_products = ["identity"]
    docs_redis_image      = "public.ecr.aws/docker/library/redis@sha256:3333333333333333333333333333333333333333333333333333333333333333"
    secret_version_ids = {
      identity-oidc-clients     = "00000000-0000-4000-8000-000000000004"
      identity-oidc-client-docs = "00000000-0000-4000-8000-000000000005"
    }
    images = {
      identity_api   = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-identity/api@sha256:cccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccc"
      docs_api       = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-docs/api@sha256:4444444444444444444444444444444444444444444444444444444444444444"
      docs_web       = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-docs/web@sha256:5555555555555555555555555555555555555555555555555555555555555555"
      docs_antivirus = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-docs/antivirus@sha256:6666666666666666666666666666666666666666666666666666666666666666"
      docs_migrate   = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-docs/migrate@sha256:7777777777777777777777777777777777777777777777777777777777777777"
    }
    identity_security_config = { mfa_primary_kid = "nonprod-2026-11", mfa_policy = "off" }
    identity_oidc_clients = [
      { client_id = "school-munaxa-demo", organisation = "munaxa-group", redirect_uris = ["https://school.test.munaxa.com/api/v1/auth/identity/callback"] },
      { client_id = "docs-munaxa-group", organisation = "munaxa-group", redirect_uris = ["https://docs.test.munaxa.com/auth/federation/callback"] },
    ]
    docs_munaxa_sign_in = { tenant = "munaxa-internal", client_id = "docs-munaxa-group" }
  }

  assert {
    condition = {
      for s in jsondecode(module.identity[0].task_definition_container_definitions)[0].secrets : s.name => s.valueFrom
      if startswith(s.name, "IDENTITY_OIDC_CLIENT_SECRETS")
      } == {
      IDENTITY_OIDC_CLIENT_SECRETS       = "arn:aws:secretsmanager:eu-central-1:229251310592:secret:munaxa-nonprod/identity-oidc-clients-GhIjKl:IDENTITY_OIDC_CLIENT_SECRETS::00000000-0000-4000-8000-000000000004"
      IDENTITY_OIDC_CLIENT_SECRETS_EXTRA = "arn:aws:secretsmanager:eu-central-1:229251310592:secret:munaxa-nonprod/identity-oidc-client-docs-MnOpQr:CLIENT_SECRETS::00000000-0000-4000-8000-000000000005"
    }
    error_message = "Identity reads School's clients from their secret and the Docs client from its own, each pinned."
  }
  assert {
    condition = {
      for s in jsondecode(module.docs_api[0].task_definition_container_definitions)[0].secrets : s.name => s.valueFrom
    }["MUNAXA_SIGN_IN_CLIENT_SECRETS"] == "arn:aws:secretsmanager:eu-central-1:229251310592:secret:munaxa-nonprod/identity-oidc-client-docs-MnOpQr:CLIENT_SECRETS::00000000-0000-4000-8000-000000000005"
    error_message = "docs-api reads the same Docs client secret, pinned to the same version."
  }
  assert {
    condition     = !strcontains(module.docs_api[0].task_definition_container_definitions, "identity-oidc-clients-GhIjKl")
    error_message = "docs-api never reads School's client secrets."
  }
  assert {
    condition     = contains(module.docs_api[0].execution_role_secret_arns, "arn:aws:secretsmanager:eu-central-1:229251310592:secret:munaxa-nonprod/identity-oidc-client-docs-MnOpQr") && contains(module.identity[0].execution_role_secret_arns, "arn:aws:secretsmanager:eu-central-1:229251310592:secret:munaxa-nonprod/identity-oidc-client-docs-MnOpQr")
    error_message = "Both execution roles may read exactly that secret."
  }
  assert {
    condition = {
      for e in jsondecode(module.docs_api[0].task_definition_container_definitions)[0].environment : e.name => e.value
      if startswith(e.name, "MUNAXA_SIGN_IN_") || e.name == "PASSWORD_SIGN_IN"
      } == {
      MUNAXA_SIGN_IN_ISSUER  = "https://id.test.munaxa.com"
      MUNAXA_SIGN_IN_TENANTS = "munaxa-internal=docs-munaxa-group"
      PASSWORD_SIGN_IN       = "disabled"
    }
    error_message = "docs-api gets Identity's issuer, the tenant and its client, and Docs passwords off (emergency stays a switch)."
  }
  assert {
    condition     = !strcontains(aws_ecs_task_definition.docs_provision[0].container_definitions, "MUNAXA_SIGN_IN")
    error_message = "docs-provision signs nobody in and holds no client secret."
  }
}

run "docs_munaxa_sign_in_off_by_default_adds_nothing" {
  command = plan

  assert {
    condition     = length(data.aws_secretsmanager_secret.identity_oidc_client_docs) == 0 && length(local.docs_munaxa_secret) == 0
    error_message = "Null reads no secret and adds nothing to Identity or Docs."
  }
}

run "docs_munaxa_sign_in_needs_its_identity_client" {
  command = plan

  variables {
    hosts = {
      identity    = "id.test.munaxa.com"
      control_api = "control-api.test.munaxa.com"
      operator    = "operator.test.munaxa.com"
      work        = "work.test.munaxa.com"
      school      = "school.test.munaxa.com"
      docs        = "docs.test.munaxa.com"
    }
    identity_security_config = { mfa_primary_kid = "nonprod-2026-11", mfa_policy = "off" }
    identity_oidc_clients    = [{ client_id = "docs-munaxa-group", organisation = "munaxa-group", redirect_uris = ["https://docs.test.munaxa.com/elsewhere"] }]
    docs_munaxa_sign_in      = { tenant = "munaxa-internal", client_id = "docs-munaxa-group" }
  }

  expect_failures = [var.docs_munaxa_sign_in]
}

run "docs_munaxa_sign_in_client_starts_with_docs" {
  command = plan

  variables {
    hosts = {
      identity    = "id.test.munaxa.com"
      control_api = "control-api.test.munaxa.com"
      operator    = "operator.test.munaxa.com"
      work        = "work.test.munaxa.com"
      school      = "school.test.munaxa.com"
      docs        = "docs.test.munaxa.com"
    }
    identity_security_config = { mfa_primary_kid = "nonprod-2026-11", mfa_policy = "off" }
    identity_oidc_clients    = [{ client_id = "munaxa-group-docs", organisation = "munaxa-group", redirect_uris = ["https://docs.test.munaxa.com/auth/federation/callback"] }]
    docs_munaxa_sign_in      = { tenant = "munaxa-internal", client_id = "munaxa-group-docs" }
  }

  expect_failures = [var.docs_munaxa_sign_in]
}

run "docs_munaxa_sign_in_client_is_bound_to_one_organisation" {
  command = plan

  variables {
    hosts = {
      identity    = "id.test.munaxa.com"
      control_api = "control-api.test.munaxa.com"
      operator    = "operator.test.munaxa.com"
      work        = "work.test.munaxa.com"
      school      = "school.test.munaxa.com"
      docs        = "docs.test.munaxa.com"
    }
    identity_security_config = { mfa_primary_kid = "nonprod-2026-11", mfa_policy = "off" }
    identity_oidc_clients    = [{ client_id = "docs-munaxa-group", organisation = "*", redirect_uris = ["https://docs.test.munaxa.com/auth/federation/callback"] }]
    docs_munaxa_sign_in      = { tenant = "munaxa-internal", client_id = "docs-munaxa-group" }
  }

  # identity_oidc_clients already refuses "*" (an organisation key only); docs_munaxa_sign_in
  # refuses it again in case that ever changes (review L-1). Terraform stops at the first.
  expect_failures = [var.identity_oidc_clients]
}
