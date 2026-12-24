# Deleting a cancelled cloud customer's data (owner decision 20 Dec 2026; munaxa-control#37,
# munaxa-docs#211, munaxa-work#189, munaxa-school#68): Control mails the 30- and 7-day reminders
# through Resend only when control_email_config is set; Work deletes in a task of its own, as the
# owner, with the storage rights to erase every version of its tenants' files, and the APIs hold
# none of them (security review 20 Dec, M-2). Applied runs
# against a mocked AWS provider (no credentials, no AWS call). Digests and ARNs are PLACEHOLDERS.
#
#   terraform init -backend=false && terraform test -filter=tests/data-deletion.tftest.hcl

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

run "control_email_off_by_default" {
  command = apply

  assert {
    condition     = !strcontains(module.control_api[0].task_definition_container_definitions, "CONTROL_EMAIL")
    error_message = "Without control_email_config Control's task definition is unchanged."
  }
}

run "control_email_reads_its_key_from_the_bundle" {
  command = apply

  variables {
    control_email_config = { from_address = "no-reply@notify.munaxa.com" }
  }

  assert {
    condition = (
      [for e in jsondecode(module.control_api[0].task_definition_container_definitions)[0].environment : e.value if e.name == "CONTROL_EMAIL_TRANSPORT"] == ["resend"] &&
      [for e in jsondecode(module.control_api[0].task_definition_container_definitions)[0].environment : e.value if e.name == "CONTROL_EMAIL_FROM"] == ["no-reply@notify.munaxa.com"] &&
      [for e in jsondecode(module.control_api[0].task_definition_container_definitions)[0].environment : e.value if e.name == "CONTROL_EMAIL_FROM_NAME"] == ["Munaxa"]
    )
    error_message = "Control sends through Resend, from the configured sender."
  }
  assert {
    condition     = strcontains(module.control_api[0].task_definition_container_definitions, "\"${aws_secretsmanager_secret.service["control-api"].arn}:CONTROL_EMAIL_RESEND_API_KEY::")
    error_message = "The Resend key is a reference into the control-api bundle, never a value."
  }
}

run "control_email_refuses_a_bad_sender" {
  command = plan

  variables {
    control_email_config = { from_address = "Not An Address" }
  }

  expect_failures = [var.control_email_config]
}

run "the_apis_hold_no_deletion_rights" {
  command = apply

  # Security review 20 Dec, M-2: the internet-facing APIs never erase old versions of files.
  assert {
    condition = (
      jsondecode(module.work_api[0].task_role_policy_json).Statement == [{
        Sid      = "TenantDocuments"
        Effect   = "Allow"
        Action   = ["s3:PutObject", "s3:GetObject"]
        Resource = ["${local.work_files_bucket.arn}/tenants/*"]
      }]
    )
    error_message = "work-api may only put and get its tenants' files."
  }
  assert {
    condition = (
      !strcontains(module.school_api[0].task_role_policy_json, "DeleteObjectVersion") &&
      !strcontains(module.school_api[0].task_role_policy_json, "ListBucketVersions")
    )
    error_message = "school-api holds no version rights."
  }
  assert {
    condition     = length(module.work_cloud_deletion) == 0
    error_message = "No deletion task unless work_data_deletion is on."
  }

  # The S3 endpoint lets the version actions through, to Munaxa's own buckets only (the deletion
  # tasks and docs-cloud-setup use them).
  assert {
    condition = (
      contains(jsondecode(aws_vpc_endpoint.s3.policy).Statement[1].Action, "s3:DeleteObjectVersion") &&
      contains(jsondecode(aws_vpc_endpoint.s3.policy).Statement[1].Action, "s3:ListBucketVersions")
    )
    error_message = "The S3 endpoint passes the version actions for Munaxa's own buckets."
  }
}

run "work_deletion_runs_alone_as_the_owner_with_its_own_rights" {
  command = apply

  variables {
    identity_email_config        = { from_address = "no-reply@mail.munaxa.com" }
    identity_oidc_clients        = [{ client_id = "school-munaxa-demo", organisation = "munaxa-group", redirect_uris = ["https://school.test.munaxa.com/api/v1/auth/identity/callback"] }]
    identity_oidc_invite_clients = ["school-munaxa-demo"]
    cloud_setup                  = { work_client_id = "work-nonprod", docs_client_id = "docs-nonprod" }
    work_data_deletion           = true
    secret_version_ids = {
      work-migrate            = "00000000-0000-4000-8000-000000000021"
      work-cloud-setup-client = "00000000-0000-4000-8000-000000000012"
    }
  }

  assert {
    condition = (
      jsondecode(module.work_cloud_deletion[0].task_role_policy_json).Statement == [
        {
          Sid      = "EraseCancelledTenantDocuments"
          Effect   = "Allow"
          Action   = ["s3:DeleteObject", "s3:DeleteObjectVersion"]
          Resource = ["${local.work_files_bucket.arn}/tenants/*"]
        },
        {
          Sid       = "ListTenantDocumentVersions"
          Effect    = "Allow"
          Action    = ["s3:ListBucketVersions"]
          Resource  = [local.work_files_bucket.arn]
          Condition = { StringLike = { "s3:prefix" = ["tenants/*"] } }
        },
      ]
    )
    error_message = "The deletion task may erase every version of its tenants' files, under tenants/ only."
  }
  assert {
    condition = (
      jsondecode(module.work_cloud_deletion[0].task_definition_container_definitions)[0].command == ["node", "dist/cloud-deletion.js"] &&
      [for e in jsondecode(module.work_cloud_deletion[0].task_definition_container_definitions)[0].environment : e.value if e.name == "WORK_CLOUD_DELETION"] == ["enabled"] &&
      length([for e in jsondecode(module.work_cloud_deletion[0].task_definition_container_definitions)[0].environment : e if e.name == "WORK_CLOUD_SETUP"]) == 0
    )
    error_message = "The task runs the deletion entry point only, not cloud setup."
  }
  assert {
    condition = (
      {
        for s in jsondecode(module.work_cloud_deletion[0].task_definition_container_definitions)[0].secrets : s.name => s.valueFrom
      }["DATABASE_URL"] == "${aws_secretsmanager_secret.service["work-migrate"].arn}:DATABASE_MIGRATION_URL::00000000-0000-4000-8000-000000000021" &&
      length([for s in jsondecode(module.work_cloud_deletion[0].task_definition_container_definitions)[0].secrets : s if s.name == "DATABASE_URL"]) == 1
    )
    error_message = "The task connects as the owner (the only role that may close and purge), never as work_app."
  }
  assert {
    condition     = contains(keys(local.work_cloud_environment), "WORK_CLOUD_SETUP") && !contains(keys(local.work_cloud_environment), "WORK_CLOUD_DELETION")
    error_message = "work-api keeps cloud setup and never runs the deletion."
  }
}

run "work_deletion_needs_cloud_setup" {
  command = plan

  variables {
    work_data_deletion = true
  }

  expect_failures = [var.work_data_deletion]
}

run "school_deletion_runs_alone_with_its_own_rights" {
  command = apply

  variables {
    identity_email_config        = { from_address = "no-reply@mail.munaxa.com" }
    identity_oidc_clients        = [{ client_id = "school-munaxa-demo", organisation = "munaxa-group", redirect_uris = ["https://school.test.munaxa.com/api/v1/auth/identity/callback"] }]
    identity_oidc_invite_clients = ["school-munaxa-demo"]
    school_identity_sign_in      = [{ school = "munaxa-demo", client_id = "school-munaxa-demo", organisation = "munaxa-group" }]
    cloud_setup                  = { work_client_id = "work-nonprod", docs_client_id = "docs-nonprod", school_client_id = "school-nonprod" }
    school_data_deletion         = true
    secret_version_ids = {
      school-cloud-setup-client = "00000000-0000-4000-8000-000000000014"
    }
  }

  assert {
    condition = (
      jsondecode(module.school_cloud_deletion[0].task_role_policy_json).Statement == [
        {
          Sid      = "EraseCancelledSchoolFiles"
          Effect   = "Allow"
          Action   = ["s3:DeleteObject", "s3:DeleteObjectVersion"]
          Resource = ["${local.school_files_bucket.arn}/tenants/*"]
        },
        {
          Sid       = "ListSchoolFileVersions"
          Effect    = "Allow"
          Action    = ["s3:ListBucketVersions"]
          Resource  = [local.school_files_bucket.arn]
          Condition = { StringLike = { "s3:prefix" = ["tenants/*"] } }
        },
      ]
    )
    error_message = "The School deletion task may erase every version of its schools' files, under tenants/ only."
  }
  assert {
    condition = (
      jsondecode(module.school_cloud_deletion[0].task_definition_container_definitions)[0].command == ["node", "dist/deletion.js"] &&
      [for e in jsondecode(module.school_cloud_deletion[0].task_definition_container_definitions)[0].environment : e.value if e.name == "SCHOOL_DELETION"] == ["enabled"] &&
      [for e in jsondecode(module.school_cloud_deletion[0].task_definition_container_definitions)[0].environment : e.value if e.name == "SCHOOL_ONBOARDING"] == ["disabled"] &&
      [for e in jsondecode(module.school_cloud_deletion[0].task_definition_container_definitions)[0].environment : e.value if e.name == "IDENTITY_SIGN_IN_DEPLOYMENT_CLIENT"] == ["school-nonprod"]
    )
    error_message = "The task runs the deletion entry point only, as the deployment's School client."
  }
  assert {
    condition = (
      length([for s in jsondecode(module.school_cloud_deletion[0].task_definition_container_definitions)[0].secrets : s if s.name == "IDENTITY_SIGN_IN_CLIENT_SECRETS_CLOUD"]) == 1 &&
      local.school_api_environment["SCHOOL_ONBOARDING"] == "enabled" &&
      !contains(keys(local.school_api_environment), "SCHOOL_DELETION")
    )
    error_message = "school-api carries out New school and never deletes; the task reads the cloud client secret."
  }
}

run "school_deletion_needs_the_school_client" {
  command = plan

  variables {
    school_data_deletion = true
  }

  expect_failures = [var.school_data_deletion]
}
