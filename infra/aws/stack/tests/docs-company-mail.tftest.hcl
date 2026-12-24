# Docs Company email (docs_company_mail; munaxa-docs Settings > Company email, owner 20 Dec 2026).
# Plan-only, mocked AWS provider.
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

run "docs_company_mail_wires_its_own_secret_and_mail_ports" {
  command = plan

  override_resource {
    target          = aws_secretsmanager_secret.service["docs-api"]
    override_during = plan
    values          = { arn = "arn:aws:secretsmanager:eu-central-1:229251310592:secret:munaxa-nonprod/docs-api-GhIjKl" }
  }
  override_data {
    target = data.aws_secretsmanager_secret.docs_company_mail[0]
    values = { arn = "arn:aws:secretsmanager:eu-central-1:229251310592:secret:munaxa-nonprod/docs-company-mail-StUvWx" }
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
    images = {
      identity_api   = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-identity/api@sha256:cccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccc"
      docs_api       = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-docs/api@sha256:4444444444444444444444444444444444444444444444444444444444444444"
      docs_web       = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-docs/web@sha256:5555555555555555555555555555555555555555555555555555555555555555"
      docs_antivirus = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-docs/antivirus@sha256:6666666666666666666666666666666666666666666666666666666666666666"
      docs_migrate   = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-docs/migrate@sha256:7777777777777777777777777777777777777777777777777777777777777777"
    }
    identity_security_config = { mfa_primary_kid = "nonprod-2026-11", mfa_policy = "off" }
    secret_version_ids = {
      docs-company-mail = "00000000-0000-4000-8000-000000000009"
    }
    docs_company_mail = { microsoft_client_id = "2754d556-7349-42b7-8f91-73ba417f1993" }
  }

  assert {
    condition = {
      for s in jsondecode(module.docs_api[0].task_definition_container_definitions)[0].secrets : s.name => s.valueFrom
      if startswith(s.name, "MAIL_SETTINGS_") || startswith(s.name, "MAIL_OAUTH_")
      } == {
      MAIL_SETTINGS_SEALING_KEY          = "arn:aws:secretsmanager:eu-central-1:229251310592:secret:munaxa-nonprod/docs-company-mail-StUvWx:SEALING_KEY::00000000-0000-4000-8000-000000000009"
      MAIL_OAUTH_MICROSOFT_CLIENT_SECRET = "arn:aws:secretsmanager:eu-central-1:229251310592:secret:munaxa-nonprod/docs-company-mail-StUvWx:MICROSOFT_CLIENT_SECRET::00000000-0000-4000-8000-000000000009"
    }
    error_message = "docs-api reads the sealing key and the Microsoft client secret from their own secret, pinned."
  }
  assert {
    condition = {
      for e in jsondecode(module.docs_api[0].task_definition_container_definitions)[0].environment : e.name => e.value
      if startswith(e.name, "MAIL_OAUTH_")
      } == {
      MAIL_OAUTH_MICROSOFT_CLIENT_ID = "2754d556-7349-42b7-8f91-73ba417f1993"
    }
    error_message = "The Microsoft client id is plain configuration; no Google sign-in until Google approves."
  }
  assert {
    condition = {
      for e in jsondecode(module.docs_api[0].task_definition_container_definitions)[0].environment : e.name => e.value
      if startswith(e.name, "OCR_") || startswith(e.name, "OFFICE_")
      } == {
      OCR_DRIVER    = "TESSERACT_WASM"
      OCR_LANGUAGES = "ara+eng"
    }
    error_message = "docs-api reads scanned text with Tesseract as WebAssembly (owner 24 Dec 2026); Office preview stays off."
  }
  assert {
    condition     = contains(module.docs_api[0].execution_role_secret_arns, "arn:aws:secretsmanager:eu-central-1:229251310592:secret:munaxa-nonprod/docs-company-mail-StUvWx")
    error_message = "The docs-api execution role may read exactly that secret."
  }
  assert {
    condition     = join(",", sort(keys(module.docs_api[0].internet_egress_ports))) == "465,587"
    error_message = "docs-api may reach mail servers on 587 and 465."
  }
  assert {
    condition     = length(module.docs_web[0].internet_egress_ports) == 0 && !strcontains(module.docs_web[0].task_definition_container_definitions, "docs-company-mail")
    error_message = "docs-web neither reaches mail servers nor reads the secret."
  }
}

run "docs_company_mail_without_microsoft_has_only_the_sealing_key" {
  command = plan

  override_resource {
    target          = aws_secretsmanager_secret.service["docs-api"]
    override_during = plan
    values          = { arn = "arn:aws:secretsmanager:eu-central-1:229251310592:secret:munaxa-nonprod/docs-api-GhIjKl" }
  }
  override_data {
    target = data.aws_secretsmanager_secret.docs_company_mail[0]
    values = { arn = "arn:aws:secretsmanager:eu-central-1:229251310592:secret:munaxa-nonprod/docs-company-mail-StUvWx" }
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
    images = {
      identity_api   = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-identity/api@sha256:cccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccc"
      docs_api       = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-docs/api@sha256:4444444444444444444444444444444444444444444444444444444444444444"
      docs_web       = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-docs/web@sha256:5555555555555555555555555555555555555555555555555555555555555555"
      docs_antivirus = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-docs/antivirus@sha256:6666666666666666666666666666666666666666666666666666666666666666"
      docs_migrate   = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-docs/migrate@sha256:7777777777777777777777777777777777777777777777777777777777777777"
    }
    identity_security_config = { mfa_primary_kid = "nonprod-2026-11", mfa_policy = "off" }
    docs_company_mail        = {}
  }

  assert {
    condition = [
      for s in jsondecode(module.docs_api[0].task_definition_container_definitions)[0].secrets : s.name
      if startswith(s.name, "MAIL_SETTINGS_") || startswith(s.name, "MAIL_OAUTH_")
    ] == ["MAIL_SETTINGS_SEALING_KEY"]
    error_message = "SMTP only: the sealing key, no Microsoft secret."
  }
}

run "docs_company_mail_off_by_default_adds_nothing" {
  command = plan

  assert {
    condition     = length(data.aws_secretsmanager_secret.docs_company_mail) == 0 && length(local.docs_company_mail_secrets) == 0 && length(local.docs_company_mail_environment) == 0
    error_message = "Null reads no secret and adds nothing to Docs."
  }
}

run "docs_company_mail_client_id_is_a_guid" {
  command = plan

  variables {
    docs_company_mail = { microsoft_client_id = "not-a-guid" }
  }

  expect_failures = [var.docs_company_mail]
}
