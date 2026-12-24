# Docs and Work make a new cloud customer by themselves (cloud_setup, cloud-setup.tf; report
# 2026-12-17-docs-work-cloud-setup). Plan-only, mocked AWS provider.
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

run "cloud_setup_wires_each_product_to_its_own_secret" {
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
  override_resource {
    target          = aws_secretsmanager_secret.service["docs-migrate"]
    override_during = plan
    values          = { arn = "arn:aws:secretsmanager:eu-central-1:229251310592:secret:munaxa-nonprod/docs-migrate-StUvWx" }
  }
  override_data {
    target = data.aws_secretsmanager_secret.identity_oidc_clients[0]
    values = { arn = "arn:aws:secretsmanager:eu-central-1:229251310592:secret:munaxa-nonprod/identity-oidc-clients-GhIjKl" }
  }
  override_data {
    target = data.aws_secretsmanager_secret.cloud_setup["identity-oidc-cloud-clients"]
    values = { arn = "arn:aws:secretsmanager:eu-central-1:229251310592:secret:munaxa-nonprod/identity-oidc-cloud-clients-Aa1111" }
  }
  override_data {
    target = data.aws_secretsmanager_secret.cloud_setup["work-cloud-setup-client"]
    values = { arn = "arn:aws:secretsmanager:eu-central-1:229251310592:secret:munaxa-nonprod/work-cloud-setup-client-Bb2222" }
  }
  override_data {
    target = data.aws_secretsmanager_secret.cloud_setup["docs-cloud-setup-client"]
    values = { arn = "arn:aws:secretsmanager:eu-central-1:229251310592:secret:munaxa-nonprod/docs-cloud-setup-client-Cc3333" }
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
    postgres_image        = "public.ecr.aws/docker/library/postgres@sha256:8888888888888888888888888888888888888888888888888888888888888888"
    secret_version_ids = {
      identity-oidc-clients       = "00000000-0000-4000-8000-000000000004"
      docs-migrate                = "00000000-0000-4000-8000-000000000006"
      identity-oidc-cloud-clients = "00000000-0000-4000-8000-000000000011"
      work-cloud-setup-client     = "00000000-0000-4000-8000-000000000012"
      docs-cloud-setup-client     = "00000000-0000-4000-8000-000000000013"
    }
    images = {
      identity_api   = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-identity/api@sha256:cccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccc"
      work_api       = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-work/api@sha256:aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"
      docs_api       = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-docs/api@sha256:4444444444444444444444444444444444444444444444444444444444444444"
      docs_web       = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-docs/web@sha256:5555555555555555555555555555555555555555555555555555555555555555"
      docs_antivirus = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-docs/antivirus@sha256:6666666666666666666666666666666666666666666666666666666666666666"
      docs_migrate   = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-docs/migrate@sha256:7777777777777777777777777777777777777777777777777777777777777777"
    }
    identity_security_config     = { mfa_primary_kid = "nonprod-2026-11", mfa_policy = "off" }
    identity_oidc_clients        = [{ client_id = "school-munaxa-demo", organisation = "munaxa-group", redirect_uris = ["https://school.test.munaxa.com/api/v1/auth/identity/callback"] }]
    identity_email_config        = { from_address = "no-reply@mail.munaxa.com" }
    identity_oidc_invite_clients = ["school-munaxa-demo"]
    cloud_setup                  = { work_client_id = "work-nonprod", docs_client_id = "docs-nonprod" }
  }

  assert {
    condition = {
      for e in jsondecode(module.identity[0].task_definition_container_definitions)[0].environment : e.name => e.value
      if startswith(e.name, "IDENTITY_OIDC_") && e.name != "IDENTITY_OIDC_PROVIDER"
      } == {
      IDENTITY_OIDC_CLIENTS              = "school-munaxa-demo|munaxa-group|https://school.test.munaxa.com/api/v1/auth/identity/callback;work-nonprod|*|https://work.test.munaxa.com/oidc/not-used;docs-nonprod|*|https://docs.test.munaxa.com/auth/federation/callback"
      IDENTITY_OIDC_ACCOUNT_INVITES      = "enabled"
      IDENTITY_OIDC_INVITE_CLIENTS       = "school-munaxa-demo,work-nonprod,docs-nonprod"
      IDENTITY_OIDC_ORGANISATION_CLIENTS = "work-nonprod,docs-nonprod"
    }
    error_message = "Identity serves both products' * clients, which may invite and create organisations, beside School's."
  }
  assert {
    condition = {
      for s in jsondecode(module.identity[0].task_definition_container_definitions)[0].secrets : s.name => s.valueFrom
    }["IDENTITY_OIDC_CLIENT_SECRETS_CLOUD"] == "arn:aws:secretsmanager:eu-central-1:229251310592:secret:munaxa-nonprod/identity-oidc-cloud-clients-Aa1111:CLIENT_SECRETS::00000000-0000-4000-8000-000000000011"
    error_message = "Identity reads the joined cloud client secrets, pinned."
  }
  assert {
    condition = {
      for e in jsondecode(module.identity[0].task_definition_container_definitions)[0].environment : e.name => e.value
    }["IDENTITY_CONTROL_APPROVAL_KEY"] == "-----BEGIN PUBLIC KEY-----\ntest\n-----END PUBLIC KEY-----"
    error_message = "Identity checks Control's approvals (a customer's second product) with the licence key's public half."
  }
  # work-api's task definition is known only after apply (its documents bucket ARN), so its two
  # inputs are checked here; services.tf merges them into work-api and nowhere else.
  assert {
    condition = (
      length(local.work_cloud_environment) == 2 &&
      local.work_cloud_environment["WORK_CLOUD_SETUP"] == "enabled" &&
      local.work_cloud_environment["WORK_CLOUD_SETUP_CLIENT_ID"] == "work-nonprod"
    )
    error_message = "work-api runs the setup worker as its own client."
  }
  assert {
    condition = (
      length(local.work_cloud_secrets) == 1 &&
      local.work_cloud_secrets[0].name == "WORK_CLOUD_SETUP_CLIENT_SECRET" &&
      local.work_cloud_secrets[0].secret_arn == "arn:aws:secretsmanager:eu-central-1:229251310592:secret:munaxa-nonprod/work-cloud-setup-client-Bb2222" &&
      local.work_cloud_secrets[0].key == "CLIENT_SECRET" &&
      local.work_cloud_secrets[0].version_id == "00000000-0000-4000-8000-000000000012"
    )
    error_message = "work-api reads only its own client secret, pinned."
  }
  assert {
    condition = {
      for e in jsondecode(module.docs_api[0].task_definition_container_definitions)[0].environment : e.name => e.value
      if contains(["TENANT_DIRECTORY_DATABASE", "TENANT_CLOUD_DATABASE_TEMPLATE", "MUNAXA_SIGN_IN_ISSUER", "MUNAXA_SIGN_IN_CLOUD_CLIENT"], e.name)
      } == {
      TENANT_DIRECTORY_DATABASE      = "edms_directory"
      TENANT_CLOUD_DATABASE_TEMPLATE = "edms_cloud_{slug}"
      MUNAXA_SIGN_IN_ISSUER          = "https://id.test.munaxa.com"
      MUNAXA_SIGN_IN_CLOUD_CLIENT    = "docs-nonprod"
    }
    error_message = "docs-api serves the directory's customers and signs them in through its cloud client."
  }
  assert {
    condition = {
      for s in jsondecode(module.docs_api[0].task_definition_container_definitions)[0].secrets : s.name => s.valueFrom
    }["MUNAXA_SIGN_IN_CLIENT_SECRETS_CLOUD"] == "arn:aws:secretsmanager:eu-central-1:229251310592:secret:munaxa-nonprod/docs-cloud-setup-client-Cc3333:CLIENT_SECRETS::00000000-0000-4000-8000-000000000013"
    error_message = "docs-api reads its own cloud client secret, pinned."
  }
  assert {
    condition     = !strcontains(module.docs_api[0].task_definition_container_definitions, "DATABASE_MIGRATION_URL")
    error_message = "docs-api never holds the owner's credential."
  }
  assert {
    condition = (
      jsondecode(module.docs_cloud_setup[0].task_definition_container_definitions)[0].command == ["node", "apps/api/dist/cloud-setup.js"] &&
      jsondecode(module.docs_cloud_setup[0].task_definition_container_definitions)[0].image == var.images.docs_api &&
      { for e in jsondecode(module.docs_cloud_setup[0].task_definition_container_definitions)[0].environment : e.name => e.value }["DOCS_CLOUD_SETUP"] == "enabled" &&
      { for e in jsondecode(module.docs_cloud_setup[0].task_definition_container_definitions)[0].environment : e.name => e.value }["QUEUE_CONSUMERS_ENABLED"] == "false"
    )
    error_message = "docs-cloud-setup is the API image running the setup entry point, without queue consumers."
  }
  assert {
    condition = {
      for s in jsondecode(module.docs_cloud_setup[0].task_definition_container_definitions)[0].secrets : s.name => s.valueFrom
    }["DATABASE_MIGRATION_URL"] == "arn:aws:secretsmanager:eu-central-1:229251310592:secret:munaxa-nonprod/docs-migrate-StUvWx:DATABASE_MIGRATION_URL::00000000-0000-4000-8000-000000000006"
    error_message = "docs-cloud-setup reads the owner URL docs-migrate uses, at the same pin, and no copy of it."
  }
  assert {
    condition     = strcontains(local.docs_dbadmin_sql, "ALTER ROLE edms_owner CREATEDB;") && strcontains(local.docs_dbadmin_sql, "REVOKE CONNECT, TEMPORARY ON DATABASE edms_directory FROM PUBLIC;") && strcontains(local.docs_dbadmin_sql, "GRANT CONNECT ON DATABASE edms_directory TO edms_owner, edms_app, edms_backup;")
    error_message = "docs-db-admin gives the owner CREATEDB and makes the directory database, closed to everybody but Docs."
  }
  assert {
    condition     = strcontains(aws_ecs_task_definition.docs_provision[0].container_definitions, "DEPLOYMENT_PROFILE") && !strcontains(aws_ecs_task_definition.docs_provision[0].container_definitions, "TENANT_DIRECTORY_DATABASE") && !strcontains(aws_ecs_task_definition.docs_provision[0].container_definitions, "TENANT_CLOUD_DATABASE_TEMPLATE")
    error_message = "docs-provision serves its one tenant and never the cloud directory."
  }
}

run "cloud_setup_off_by_default_adds_nothing" {
  command = plan

  assert {
    condition     = length(data.aws_secretsmanager_secret.cloud_setup) == 0 && length(module.docs_cloud_setup) == 0 && length(local.cloud_oidc_clients) == 0 && length(local.docs_dbadmin_cloud_sql) == 0 && length(local.work_cloud_environment) == 0 && length(local.docs_cloud_environment) == 0
    error_message = "Null reads no secret, adds no task and changes no service."
  }
}

run "cloud_setup_client_ids_name_their_product" {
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
    identity_oidc_clients    = [{ client_id = "school-munaxa-demo", organisation = "munaxa-group", redirect_uris = ["https://school.test.munaxa.com/api/v1/auth/identity/callback"] }]
    cloud_setup              = { work_client_id = "nonprod-work", docs_client_id = "docs-nonprod" }
  }

  expect_failures = [var.cloud_setup]
}

run "cloud_setup_needs_the_identity_provider_on" {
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
    cloud_setup = { work_client_id = "work-nonprod", docs_client_id = "docs-nonprod" }
  }

  expect_failures = [var.cloud_setup]
}

run "cloud_setup_school_part_is_off_without_its_client" {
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
    images = {
      identity_api   = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-identity/api@sha256:cccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccc"
      work_api       = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-work/api@sha256:aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"
      school_api     = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-school/api@sha256:bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb"
      docs_api       = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-docs/api@sha256:4444444444444444444444444444444444444444444444444444444444444444"
      docs_web       = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-docs/web@sha256:5555555555555555555555555555555555555555555555555555555555555555"
      docs_antivirus = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-docs/antivirus@sha256:6666666666666666666666666666666666666666666666666666666666666666"
      docs_migrate   = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-docs/migrate@sha256:7777777777777777777777777777777777777777777777777777777777777777"
    }
    identity_security_config = { mfa_primary_kid = "nonprod-2026-11", mfa_policy = "off" }
    db_bootstrap_products    = ["identity"]
    docs_redis_image         = "public.ecr.aws/docker/library/redis@sha256:3333333333333333333333333333333333333333333333333333333333333333"
    postgres_image           = "public.ecr.aws/docker/library/postgres@sha256:8888888888888888888888888888888888888888888888888888888888888888"
    identity_oidc_clients    = [{ client_id = "school-munaxa-demo", organisation = "munaxa-group", redirect_uris = ["https://school.test.munaxa.com/api/v1/auth/identity/callback"] }]
    identity_email_config    = { from_address = "no-reply@mail.munaxa.com" }
    cloud_setup              = { work_client_id = "work-nonprod", docs_client_id = "docs-nonprod" }
  }

  assert {
    condition     = !local.school_cloud_on && length(local.school_cloud_environment) == 0 && length(local.school_cloud_secrets) == 0 && !contains(keys(local.cloud_secret_keys), "school-cloud-setup-client")
    error_message = "Without school_client_id nothing changes for School."
  }
}

run "cloud_setup_school_client_carries_out_new_school" {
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
    images = {
      identity_api   = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-identity/api@sha256:cccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccc"
      work_api       = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-work/api@sha256:aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"
      school_api     = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-school/api@sha256:bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb"
      docs_api       = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-docs/api@sha256:4444444444444444444444444444444444444444444444444444444444444444"
      docs_web       = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-docs/web@sha256:5555555555555555555555555555555555555555555555555555555555555555"
      docs_antivirus = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-docs/antivirus@sha256:6666666666666666666666666666666666666666666666666666666666666666"
      docs_migrate   = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-docs/migrate@sha256:7777777777777777777777777777777777777777777777777777777777777777"
    }
    identity_security_config = { mfa_primary_kid = "nonprod-2026-11", mfa_policy = "off" }
    db_bootstrap_products    = ["identity"]
    docs_redis_image         = "public.ecr.aws/docker/library/redis@sha256:3333333333333333333333333333333333333333333333333333333333333333"
    postgres_image           = "public.ecr.aws/docker/library/postgres@sha256:8888888888888888888888888888888888888888888888888888888888888888"
    identity_oidc_clients    = [{ client_id = "school-munaxa-demo", organisation = "munaxa-group", redirect_uris = ["https://school.test.munaxa.com/api/v1/auth/identity/callback"] }]
    identity_email_config    = { from_address = "no-reply@mail.munaxa.com" }
    cloud_setup              = { work_client_id = "work-nonprod", docs_client_id = "docs-nonprod", school_client_id = "school-nonprod" }
  }

  assert {
    condition = (
      local.school_cloud_on &&
      length(local.school_cloud_environment) == 2 &&
      local.school_cloud_environment["SCHOOL_ONBOARDING"] == "enabled" &&
      local.school_cloud_environment["IDENTITY_SIGN_IN_DEPLOYMENT_CLIENT"] == "school-nonprod" &&
      local.school_cloud_secrets[0].name == "IDENTITY_SIGN_IN_CLIENT_SECRETS_CLOUD" &&
      local.school_cloud_secrets[0].key == "CLIENT_SECRETS" &&
      local.school_api_environment["IDENTITY_SIGN_IN"] == "enabled"
    )
    error_message = "school-api runs New school as the deployment's own client, its secret from school-cloud-setup-client."
  }
  assert {
    condition = (
      contains(local.cloud_client_ids, "school-nonprod") &&
      [for c in local.cloud_oidc_clients : c.redirect_uris[0] if c.client_id == "school-nonprod"] == ["https://school.test.munaxa.com/api/v1/auth/identity/callback"] &&
      [for c in local.cloud_oidc_clients : c.organisation if c.client_id == "school-nonprod"] == ["*"]
    )
    error_message = "Identity serves School's client for organisation *, returning to the School callback."
  }
}

run "cloud_setup_school_client_names_school" {
  command = plan

  variables {
    identity_oidc_clients    = [{ client_id = "school-munaxa-demo", organisation = "munaxa-group", redirect_uris = ["https://school.test.munaxa.com/api/v1/auth/identity/callback"] }]
    identity_email_config    = { from_address = "no-reply@mail.munaxa.com" }
    cloud_setup              = { work_client_id = "work-nonprod", docs_client_id = "docs-nonprod", school_client_id = "nonprod-school" }
    identity_security_config = { mfa_primary_kid = "nonprod-2026-11", mfa_policy = "off" }
  }

  expect_failures = [var.cloud_setup]
}
