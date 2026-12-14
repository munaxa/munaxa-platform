# Plan-only tests with a mocked AWS provider: no credentials, no AWS call. They check the shape of
# each stage and that the guardrails refuse what they must.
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

run "idle_testing_has_no_edge_and_no_services" {
  command = plan

  assert {
    condition     = length(aws_lb.main) == 0 && length(aws_lb_listener.https) == 0
    error_message = "The ALB must not exist between Testing sessions."
  }
  assert {
    condition     = length(module.identity) == 0 && length(module.work_api) == 0
    error_message = "No service is defined without an image."
  }
  assert {
    condition     = aws_db_instance.main.publicly_accessible == false && aws_db_instance.main.storage_encrypted
    error_message = "The database is private and encrypted."
  }
  assert {
    condition     = length(aws_secretsmanager_secret.service) == 8
    error_message = "One bundle per service and per migration job."
  }
}

run "session_runs_every_service_behind_the_edge" {
  command = plan

  variables {
    edge_enabled          = true
    services_enabled      = true
    operator_access       = { team_domain = "https://munaxa-test.cloudflareaccess.com", audience = "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa" }
    valkey_image          = "public.ecr.aws/docker/library/valkey@sha256:1111111111111111111111111111111111111111111111111111111111111111"
    postgres_image        = "public.ecr.aws/docker/library/postgres@sha256:2222222222222222222222222222222222222222222222222222222222222222"
    db_bootstrap_products = ["identity", "control", "work", "school"]
    images = {
      identity_api     = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-identity/api@sha256:aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"
      identity_migrate = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-identity/migrate@sha256:aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaab"
      control_api      = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-control/api@sha256:bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb"
      control_migrate  = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-control/migrate@sha256:cccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccc"
      control_portal   = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-control/portal@sha256:dddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddd"
      work_api         = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-work/api@sha256:eeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeee"
      work_admin       = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-work/admin@sha256:ffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff"
      work_migrate     = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-work/migrate@sha256:fffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffe"
      school_api       = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-school/api@sha256:0000000000000000000000000000000000000000000000000000000000000000"
      school_admin     = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-school/admin@sha256:0000000000000000000000000000000000000000000000000000000000000001"
      school_migrate   = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-school/migrate@sha256:0000000000000000000000000000000000000000000000000000000000000002"
    }
  }

  assert {
    condition     = length(aws_ecs_task_definition.identity_bootstrap) == 1 && length(aws_iam_role.identity_bootstrap_execution) == 1
    error_message = "Identity's first-operator task is registered."
  }
  assert {
    condition     = length(aws_lb.main) == 1 && aws_lb_listener.https[0].ssl_policy == "ELBSecurityPolicy-TLS13-1-2-2021-06"
    error_message = "A session has one ALB with a TLS 1.2+ policy."
  }
  assert {
    condition     = length(aws_vpc_security_group_egress_rule.alb_to_service) == 7
    error_message = "The ALB reaches the seven routed task groups, each on its own port."
  }
  assert {
    condition     = aws_lb_listener_rule.control_admin_refused[0].action[0].fixed_response[0].status_code == "403"
    error_message = "The Control admin API is refused on the products' host."
  }
  assert {
    condition     = aws_lb_listener_rule.operator_refused[0].priority == 39
    error_message = "The operator host refuses every request the allow-listed rules did not take."
  }
  assert {
    condition     = length(module.migrate) == 3 && length(module.control_migrate) == 1
    error_message = "Every product has a migration task."
  }
  assert {
    condition     = length(aws_kms_key.licence) == 1 && aws_kms_key.licence[0].customer_master_key_spec == "ECC_NIST_P256" && aws_kms_key.licence[0].key_usage == "SIGN_VERIFY"
    error_message = "Control signs with a P-256 KMS key."
  }
  assert {
    condition     = length(aws_ecs_task_definition.db_admin) == 1
    error_message = "The db-admin task is registered once its image is set."
  }
  assert {
    condition     = length(aws_scheduler_schedule.control_sweep) == 0
    error_message = "Testing runs no schedule."
  }
  assert {
    condition     = local.operator_open && local.operator_access_environment.OPERATOR_ACCESS_AUDIENCE == "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa" && local.operator_access_environment.OPERATOR_ACCESS_TEAM_DOMAIN == "https://munaxa-test.cloudflareaccess.com"
    error_message = "With Cloudflare Access the operator host opens and Control's API and portal get its team domain and AUD tag."
  }
  assert {
    condition = (
      !contains(local.licence_policy.Statement[0].Action, "kms:Sign") &&
      !contains(local.licence_policy.Statement[0].Action, "kms:CreateGrant") &&
      !contains(local.licence_policy.Statement[0].Action, "kms:*") &&
      contains(local.licence_policy.Statement[0].Action, "kms:PutKeyPolicy")
    )
    error_message = "The account administers the licence key, keeps PutKeyPolicy for recovery, and cannot sign or grant."
  }
  assert {
    condition = (
      local.licence_policy.Statement[1].Principal.AWS == "arn:aws:iam::229251310592:role/munaxa-shared/munaxa-test-control-api-task" &&
      local.licence_policy.Statement[1].Action == "kms:Sign" &&
      local.licence_policy.Statement[1].Condition.StringEquals["kms:SigningAlgorithm"] == "ECDSA_SHA_256" &&
      local.licence_policy.Statement[1].Condition.StringEquals["kms:MessageType"] == "DIGEST"
    )
    error_message = "Only the control-api task role signs, and only ES256 digests."
  }
  assert {
    condition = (
      local.licence_policy.Statement[2].Effect == "Deny" && local.licence_policy.Statement[2].Action == "kms:Sign" &&
      local.licence_policy.Statement[2].Condition.ArnNotEquals["aws:PrincipalArn"] == "arn:aws:iam::229251310592:role/munaxa-shared/munaxa-test-control-api-task" &&
      local.licence_policy.Statement[3].Effect == "Deny" && local.licence_policy.Statement[3].Action == "kms:CreateGrant"
    )
    error_message = "Every other principal is refused kms:Sign, and nobody may create a grant."
  }
  assert {
    condition     = length(local.licence_policy.Statement) == 4
    error_message = "The licence key policy holds exactly the four statements reviewed."
  }
}

run "the_operator_host_stays_closed_without_access_or_ranges" {
  command = plan
  variables {
    edge_enabled     = true
    services_enabled = true
    images = {
      identity_api = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-identity/api@sha256:aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"
    }
  }
  assert {
    condition     = !local.operator_open && aws_lb_listener_rule.operator_refused[0].priority == 39
    error_message = "With neither Access nor ranges the operator host is not routed, and rule 39 refuses it."
  }
}

run "operator_ranges_alone_open_the_host" {
  command = plan
  variables {
    operator_cidrs = ["203.0.113.0/24"]
  }
  assert {
    condition     = local.operator_open && length(local.operator_access_environment) == 0
    error_message = "Operator ranges open the host without Access settings."
  }
}

# Cloudflare in front (cloudflare_front, ../cloudflare-front.md): off, the ALB takes the whole
# internet on exactly the two rules it always had; on, only Cloudflare's ranges and the operator
# ranges, and the apps count two proxies.
run "the_alb_is_open_to_the_internet_without_cloudflare_front" {
  command = plan
  assert {
    condition     = length(setsymmetricdifference(keys(aws_vpc_security_group_ingress_rule.alb), ["80", "443"])) == 0 && aws_vpc_security_group_ingress_rule.alb["443"].cidr_ipv4 == "0.0.0.0/0"
    error_message = "Without cloudflare_front the ALB keeps its two internet rules, under their old keys."
  }
  assert {
    condition     = local.proxy_hops == "1"
    error_message = "Without cloudflare_front the ALB is the one proxy."
  }
}

run "cloudflare_front_takes_only_cloudflare_and_operator_ranges" {
  command = plan
  variables {
    cloudflare_front = true
    operator_cidrs   = ["203.0.113.0/24"]
  }
  assert {
    condition     = length(aws_vpc_security_group_ingress_rule.alb) == 2 * (length(var.cloudflare_ipv4_ranges) + 1)
    error_message = "With cloudflare_front the ALB takes 80 and 443 from each Cloudflare range and each operator range."
  }
  assert {
    condition     = alltrue([for r in aws_vpc_security_group_ingress_rule.alb : r.cidr_ipv4 != "0.0.0.0/0"])
    error_message = "With cloudflare_front nothing reaches the ALB from the whole internet."
  }
  assert {
    condition     = contains([for r in aws_vpc_security_group_ingress_rule.alb : r.cidr_ipv4], "203.0.113.0/24")
    error_message = "An operator host left DNS-only still reaches the ALB from the operator ranges."
  }
  assert {
    condition     = local.proxy_hops == "2"
    error_message = "Behind Cloudflare and the ALB the apps trust two proxy hops."
  }
}

run "cloudflare_ranges_are_never_the_whole_internet" {
  command = plan
  variables {
    cloudflare_ipv4_ranges = ["0.0.0.0/0"]
  }
  expect_failures = [var.cloudflare_ipv4_ranges]
}

run "control_without_access_or_identity_mfa_is_refused" {
  command = plan
  variables {
    images = {
      control_portal = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-control/portal@sha256:dddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddd"
    }
  }
  expect_failures = [var.operator_access]
}

run "control_with_identity_mfa_off_and_no_access_is_refused" {
  command = plan
  variables {
    identity_security_config = { mfa_primary_kid = "mfa-nonprod-2026-11", mfa_policy = "off" }
    images = {
      control_api = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-control/api@sha256:bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb"
    }
  }
  expect_failures = [var.operator_access]
}

# The AWS-native default (../../OPERATOR-ACCESS.md): no Cloudflare Access, the operator host open
# only from operator_cidrs at the ALB, and Control requiring Identity's mfa claim.
run "control_runs_aws_native_without_cloudflare_access" {
  command = plan
  variables {
    edge_enabled             = true
    operator_cidrs           = ["203.0.113.7/32"]
    identity_security_config = { mfa_primary_kid = "mfa-nonprod-2026-11", mfa_policy = "privileged", mfa_privileged_roles = ["control-operator-admin"] }
    images = {
      identity_api   = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-identity/api@sha256:aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"
      control_api    = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-control/api@sha256:bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb"
      control_portal = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-control/portal@sha256:dddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddd"
    }
  }
  assert {
    condition     = local.operator_open && length(local.operator_access_environment) == 0 && local.control_require_mfa
    error_message = "Without Access, operator ranges open the host, Control gets no OPERATOR_ACCESS_* setting and requires Identity MFA."
  }
  assert {
    condition     = aws_lb_listener_rule.operator_refused[0].priority == 39
    error_message = "Every other source on the operator host is refused by rule 39."
  }
}

run "a_malformed_access_setting_is_refused" {
  command = plan
  variables {
    operator_access = { team_domain = "https://munaxa.example.com", audience = "short" }
  }
  expect_failures = [var.operator_access]
}

# Withdrawn digests (withdrawn-images.tf): every one is refused, one run each, so a digest dropped
# from the list by mistake fails here.
run "withdrawn_control_api_a24c568_is_refused" {
  command = plan
  variables {
    images = {
      control_api = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-control/api@sha256:d6bf8c3c9bdd9b2d6bf67e16412f9a1bfdda19fdf67ff47cee627c63c41b7ce1"
    }
  }
  expect_failures = [var.images]
}

run "withdrawn_control_migrate_a24c568_is_refused" {
  command = plan
  variables {
    images = {
      control_migrate = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-control/migrate@sha256:203079c9ecda08a16803a9fc9785f51aa5930706dd1c119a7edc3aceb2822c18"
    }
  }
  expect_failures = [var.images]
}

run "withdrawn_control_portal_a24c568_is_refused" {
  command = plan
  variables {
    images = {
      control_portal = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-control/portal@sha256:5a76933c875444c7f6a4067c6219eef4c25698b4e6e924a9b2a5fd69e89c63b1"
    }
  }
  expect_failures = [var.images]
}

run "withdrawn_work_api_b490b25_is_refused" {
  command = plan
  variables {
    images = {
      work_api = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-work/api@sha256:39a89a6fa02c556a7c135c6b5fd801ba563c0bc62883ab2f8cd863db929e3d2e"
    }
  }
  expect_failures = [var.images]
}

run "withdrawn_work_admin_b490b25_is_refused" {
  command = plan
  variables {
    images = {
      work_admin = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-work/admin@sha256:c06bb7ef50f21f857ddab1f762f8500110d7c90b03b616347a53f3afdb731fdf"
    }
  }
  expect_failures = [var.images]
}

run "withdrawn_work_migrate_b490b25_is_refused" {
  command = plan
  variables {
    images = {
      work_migrate = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-work/migrate@sha256:ca8c02d9e67cb703b85da4f91e3042234052529c85e7c9f42e0a4966613350fe"
    }
  }
  expect_failures = [var.images]
}

run "withdrawn_identity_api_5a5994f_is_refused" {
  command = plan
  variables {
    images = {
      identity_api = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-identity/api@sha256:848d33c086ae72f6b478bc605b97e64628dcae00477e751a170847b7ea565c97"
    }
  }
  expect_failures = [var.images]
}

run "withdrawn_identity_migrate_5a5994f_is_refused" {
  command = plan
  variables {
    images = {
      identity_migrate = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-identity/migrate@sha256:df44505d9ec562020c659b47c58289ef88d7533aa7e9ed23d74f237a0d6c3ada"
    }
  }
  expect_failures = [var.images]
}

run "withdrawn_identity_api_5277d71_is_refused" {
  command = plan
  variables {
    images = {
      identity_api = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-identity/api@sha256:71d01fdf82b8d92032d7580963e9ecdb263c8a2533484c5e8701dca1e93c8156"
    }
  }
  expect_failures = [var.images]
}

run "withdrawn_identity_migrate_5277d71_is_refused" {
  command = plan
  variables {
    images = {
      identity_migrate = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-identity/migrate@sha256:d175ef37601673dc744144d62a15515b4b0823f1dd21204753f37d158e2a0820"
    }
  }
  expect_failures = [var.images]
}

run "withdrawn_identity_api_2db6ed9_is_refused" {
  command = plan
  variables {
    images = {
      identity_api = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-identity/api@sha256:9a8c6ebdc9a5ff33f07bb56760e3856f5a7819550b737db72bba4b0d794b3c3b"
    }
  }
  expect_failures = [var.images]
}

run "withdrawn_identity_migrate_2db6ed9_is_refused" {
  command = plan
  variables {
    images = {
      identity_migrate = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-identity/migrate@sha256:5f3bdcce0bef560da5c9843a9be583e3c53508b0e8d11754213eb6df8734b874"
    }
  }
  expect_failures = [var.images]
}

# D-SSL-2026-11 retired (2 Dec 2026, report 2026-12-02-testing-latest-versions): every digest of the
# withdrawn-images.tf D-SSL block is refused, one run each.
run "withdrawn_dssl_identity_api_0b94951_b69d9481_is_refused" {
  command = plan
  variables {
    images = {
      identity_api = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-identity/api@sha256:b69d9481e43269b5061e3f70a421a41b007bac0d3a0e17b49f8906fe78fd4caa"
    }
  }
  expect_failures = [var.images]
}

run "withdrawn_dssl_identity_migrate_0b94951_f44593fa_is_refused" {
  command = plan
  variables {
    images = {
      identity_migrate = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-identity/migrate@sha256:f44593fa3f0021eb301f9270849cc7498012247b50cbf8a5e8dc586f14616462"
    }
  }
  expect_failures = [var.images]
}

run "withdrawn_dssl_identity_api_6dbf35d_98d494ed_is_refused" {
  command = plan
  variables {
    images = {
      identity_api = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-identity/api@sha256:98d494ed016e6702e2bd4fee1533be0d672fcb322a14ea8cc6b4287d8324de1f"
    }
  }
  expect_failures = [var.images]
}

run "withdrawn_dssl_identity_migrate_6dbf35d_726ace44_is_refused" {
  command = plan
  variables {
    images = {
      identity_migrate = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-identity/migrate@sha256:726ace441fd4a520c01ef3a92162059c92fc6ac267c83e627c62eb85990cc032"
    }
  }
  expect_failures = [var.images]
}

run "withdrawn_dssl_identity_api_c721a8e_d24ee375_is_refused" {
  command = plan
  variables {
    images = {
      identity_api = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-identity/api@sha256:d24ee375e3fced5f354b471548ee70ba686085cb90becd0e941545c60dce7277"
    }
  }
  expect_failures = [var.images]
}

run "withdrawn_dssl_identity_migrate_c721a8e_05487060_is_refused" {
  command = plan
  variables {
    images = {
      identity_migrate = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-identity/migrate@sha256:05487060aed34395fd0e32958d01b1382b38c63cd4ee2ef1e0a8ed95b2370eef"
    }
  }
  expect_failures = [var.images]
}

run "withdrawn_dssl_identity_api_7641300_cd3b3180_is_refused" {
  command = plan
  variables {
    images = {
      identity_api = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-identity/api@sha256:cd3b3180a75778d04b1564f74eed8eea7e1622bbc21e72bae9ec4c66af7f09d9"
    }
  }
  expect_failures = [var.images]
}

run "withdrawn_dssl_identity_migrate_7641300_760e16b3_is_refused" {
  command = plan
  variables {
    images = {
      identity_migrate = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-identity/migrate@sha256:760e16b3e28cf8eb89827988d39b7ebc1c81db8f9d3a33d8336b49eed27b295c"
    }
  }
  expect_failures = [var.images]
}

run "withdrawn_dssl_identity_api_101ef90_53cadf04_is_refused" {
  command = plan
  variables {
    images = {
      identity_api = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-identity/api@sha256:53cadf045e8522fae6a9e70f683b9c5b6cebd352466ccdcaac8bca3ac83b5073"
    }
  }
  expect_failures = [var.images]
}

run "withdrawn_dssl_identity_api_ab390ae_979d5964_is_refused" {
  command = plan
  variables {
    images = {
      identity_api = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-identity/api@sha256:979d5964d430fae9555f44e3a766dce17b3b82c211a81e10dd2eb8b889b0db30"
    }
  }
  expect_failures = [var.images]
}

run "withdrawn_dssl_identity_api_c75c3f3_4f2d9a3c_is_refused" {
  command = plan
  variables {
    images = {
      identity_api = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-identity/api@sha256:4f2d9a3c08e21555cfa39bd25a6be58c988a39705f0f0d21e1c3c4f66893f03f"
    }
  }
  expect_failures = [var.images]
}

run "withdrawn_dssl_identity_migrate_101ef90_9d11e0ce_is_refused" {
  command = plan
  variables {
    images = {
      identity_migrate = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-identity/migrate@sha256:9d11e0ceddc8d210a497a5c390a81fd93997c083906bec8ef8eba7a8ccfbe196"
    }
  }
  expect_failures = [var.images]
}

run "withdrawn_dssl_identity_api_4ba5568_6c13e5df_is_refused" {
  command = plan
  variables {
    images = {
      identity_api = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-identity/api@sha256:6c13e5df90f3f8ecb4923c62c0858229f9f0a7b9deb49d28c7edb2781050f0e1"
    }
  }
  expect_failures = [var.images]
}

run "withdrawn_dssl_identity_migrate_4ba5568_301bda7a_is_refused" {
  command = plan
  variables {
    images = {
      identity_migrate = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-identity/migrate@sha256:301bda7a790683b157017af165f66de516cddb0446cd0afa6ce74b6dec34e951"
    }
  }
  expect_failures = [var.images]
}

run "withdrawn_dssl_control_api_744765d_6c79f98e_is_refused" {
  command = plan
  variables {
    images = {
      control_api = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-control/api@sha256:6c79f98ede5159aabae316ad2f29c5e85b99e6bc011265a16da4d75fb44f88f0"
    }
  }
  expect_failures = [var.images]
}

run "withdrawn_dssl_control_migrate_744765d_0ae0db81_is_refused" {
  command = plan
  variables {
    images = {
      control_migrate = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-control/migrate@sha256:0ae0db81a6c1eb07068f8bb330379664f15ec3d4cbcadc519cf968082da723a9"
    }
  }
  expect_failures = [var.images]
}

run "withdrawn_dssl_control_portal_744765d_752fea31_is_refused" {
  command = plan
  variables {
    images = {
      control_portal = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-control/portal@sha256:752fea31c1f0ac6dbcdffc0d5d1bfcd0348eb84e5f7008aad77f645275f64ca6"
    }
  }
  expect_failures = [var.images]
}

run "withdrawn_dssl_control_api_659c8b8_885e694f_is_refused" {
  command = plan
  variables {
    images = {
      control_api = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-control/api@sha256:885e694f175a4b7b4fd320b96188422f425ebba66fe49eccdc8d67d9fc57e0e7"
    }
  }
  expect_failures = [var.images]
}

run "withdrawn_dssl_control_migrate_659c8b8_b871492f_is_refused" {
  command = plan
  variables {
    images = {
      control_migrate = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-control/migrate@sha256:b871492f32224fabd144f5aeb38aab4c099b88415dd5319c0ddf4d3440a065f9"
    }
  }
  expect_failures = [var.images]
}

run "withdrawn_dssl_control_portal_659c8b8_030be812_is_refused" {
  command = plan
  variables {
    images = {
      control_portal = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-control/portal@sha256:030be8122e190c83eb5d085d55ab823880ee092e26465509f6baa29ec42df2b9"
    }
  }
  expect_failures = [var.images]
}

run "withdrawn_dssl_control_api_5c88e86_77607fbf_is_refused" {
  command = plan
  variables {
    images = {
      control_api = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-control/api@sha256:77607fbfc950e9c7ca1d1e6ca55b8f1652ed6f766eca09820e94a1c5d60feac1"
    }
  }
  expect_failures = [var.images]
}

run "withdrawn_dssl_control_portal_5c88e86_21f11652_is_refused" {
  command = plan
  variables {
    images = {
      control_portal = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-control/portal@sha256:21f116527971e18fecc048fe329f7ac82b18fed7eb03f6362091503ffc7d9392"
    }
  }
  expect_failures = [var.images]
}

run "withdrawn_dssl_docs_api_9348aab_febeaca7_is_refused" {
  command = plan
  variables {
    images = {
      docs_api = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-docs/api@sha256:febeaca7bb1e58b261677c30cc4aabeec7d00896b40155f89ead903597be073d"
    }
  }
  expect_failures = [var.images]
}

run "withdrawn_dssl_docs_web_9348aab_28e22b96_is_refused" {
  command = plan
  variables {
    images = {
      docs_web = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-docs/web@sha256:28e22b96ada6237abef4f53470c1d13723bb70931ae8dfa774df8d536cbb48cd"
    }
  }
  expect_failures = [var.images]
}

run "withdrawn_dssl_docs_migrate_9348aab_4d00650b_is_refused" {
  command = plan
  variables {
    images = {
      docs_migrate = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-docs/migrate@sha256:4d00650b9759a64889cf2c95a3c10cb508787737af2d69aff64c23ba56e66ae8"
    }
  }
  expect_failures = [var.images]
}

run "withdrawn_dssl_docs_api_cec7bcc_9f8f474a_is_refused" {
  command = plan
  variables {
    images = {
      docs_api = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-docs/api@sha256:9f8f474ae77f6655da697dddaa8cd18fec80ab592fa5d45105ed168192bbcedf"
    }
  }
  expect_failures = [var.images]
}

run "withdrawn_dssl_docs_web_cec7bcc_b01dd006_is_refused" {
  command = plan
  variables {
    images = {
      docs_web = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-docs/web@sha256:b01dd00693778ca361f29e1e14ed31c387e3f8602ebcd6c1a5b6797f8293a061"
    }
  }
  expect_failures = [var.images]
}

run "withdrawn_dssl_docs_migrate_cec7bcc_e174393d_is_refused" {
  command = plan
  variables {
    images = {
      docs_migrate = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-docs/migrate@sha256:e174393d907f6202fe8457970ad2997601043033cffe1b01367c316fdf7d3f07"
    }
  }
  expect_failures = [var.images]
}

run "withdrawn_dssl_docs_api_75cdcc3_62a563cb_is_refused" {
  command = plan
  variables {
    images = {
      docs_api = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-docs/api@sha256:62a563cb84a020372ddc3370693c6f8556e16a635641276de949f15ba45dd693"
    }
  }
  expect_failures = [var.images]
}

run "withdrawn_dssl_docs_web_75cdcc3_224bc621_is_refused" {
  command = plan
  variables {
    images = {
      docs_web = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-docs/web@sha256:224bc621630dbc678b76439f6c3398245b2cdc9b2b5f3617c40e9f586a5153ee"
    }
  }
  expect_failures = [var.images]
}

run "withdrawn_dssl_docs_migrate_75cdcc3_b5afba10_is_refused" {
  command = plan
  variables {
    images = {
      docs_migrate = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-docs/migrate@sha256:b5afba103ac07e7786ac92df6fc2e7a67941f5e54a53a05d968deec183c8c5c5"
    }
  }
  expect_failures = [var.images]
}

run "withdrawn_dssl_work_api_ad96f98_2ea32201_is_refused" {
  command = plan
  variables {
    images = {
      work_api = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-work/api@sha256:2ea322011ab46b4d041ac3c4f35803835f39d1dfa7be282639f81f1485cb6be7"
    }
  }
  expect_failures = [var.images]
}

run "withdrawn_dssl_work_api_60065ed_3462ef54_is_refused" {
  command = plan
  variables {
    images = {
      work_api = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-work/api@sha256:3462ef5486a7e158b0c5188d8b483214e54c32b68a792b35b53bbf3770bf4f3d"
    }
  }
  expect_failures = [var.images]
}

run "withdrawn_dssl_work_admin_ad96f98_6aee624d_is_refused" {
  command = plan
  variables {
    images = {
      work_admin = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-work/admin@sha256:6aee624db2573255b92f487d1e923dd2f3befa1c8266aaab8fac878c10f99517"
    }
  }
  expect_failures = [var.images]
}

run "withdrawn_dssl_work_migrate_ad96f98_ac693b02_is_refused" {
  command = plan
  variables {
    images = {
      work_migrate = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-work/migrate@sha256:ac693b0280c0a82a6923eea417817c70392e204daed3f7669ee13ee47fc1041a"
    }
  }
  expect_failures = [var.images]
}

run "withdrawn_dssl_school_api_c51dd62_a6541698_is_refused" {
  command = plan
  variables {
    images = {
      school_api = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-school/api@sha256:a6541698a5f58777c8f91464a1bca47be22669e0d2591845d6b3175693c94d03"
    }
  }
  expect_failures = [var.images]
}

run "withdrawn_dssl_school_admin_c51dd62_b0ed1eff_is_refused" {
  command = plan
  variables {
    images = {
      school_admin = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-school/admin@sha256:b0ed1eff0fd914c04f1d2d5532599d0d9641305d39cab85f4fb49e0f9ef3dbe3"
    }
  }
  expect_failures = [var.images]
}

run "withdrawn_dssl_school_migrate_c51dd62_7aa8a73e_is_refused" {
  command = plan
  variables {
    images = {
      school_migrate = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-school/migrate@sha256:7aa8a73e581dccefacef01875bf4b85aafd3acb21738c3a59e7ba601d1c2e14a"
    }
  }
  expect_failures = [var.images]
}

run "withdrawn_dssl_school_api_5f90e49_39caff7e_is_refused" {
  command = plan
  variables {
    images = {
      school_api = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-school/api@sha256:39caff7ef9215d827c55b336df368f1736b9727fd18bc38e651e638de94ec597"
    }
  }
  expect_failures = [var.images]
}

run "withdrawn_dssl_school_admin_5f90e49_3d6705e0_is_refused" {
  command = plan
  variables {
    images = {
      school_admin = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-school/admin@sha256:3d6705e0333d9d66afa18ca60bb6e4c63c6da9f270c9bfceced4cc6ee18e856d"
    }
  }
  expect_failures = [var.images]
}

run "withdrawn_dssl_school_migrate_5f90e49_bdb7958a_is_refused" {
  command = plan
  variables {
    images = {
      school_migrate = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-school/migrate@sha256:bdb7958a920a30c5e4b84879988a3ccfd1dabef819585f077fa8c08d24014597"
    }
  }
  expect_failures = [var.images]
}

run "withdrawn_dssl_identity_api_e86abe9_769cc600_is_refused" {
  command = plan
  variables {
    images = {
      identity_api = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-identity/api@sha256:769cc60056b3c41f5b51651d1d55d2089f8cde90e2e796f4fff747f652ae4e4c"
    }
  }
  expect_failures = [var.images]
}

run "withdrawn_dssl_identity_migrate_e86abe9_3065c906_is_refused" {
  command = plan
  variables {
    images = {
      identity_migrate = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-identity/migrate@sha256:3065c90619fddb9e9512b689c78793f577b3342d6d4d79d13bbcf87282a626a9"
    }
  }
  expect_failures = [var.images]
}

run "withdrawn_dssl_control_api_b4733e7_fd6fa601_is_refused" {
  command = plan
  variables {
    images = {
      control_api = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-control/api@sha256:fd6fa601e7e36a42c53d58026b60085fb0b78e39758ac37101c3711e9be9055b"
    }
  }
  expect_failures = [var.images]
}

run "withdrawn_dssl_control_migrate_b4733e7_de9130f1_is_refused" {
  command = plan
  variables {
    images = {
      control_migrate = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-control/migrate@sha256:de9130f11a8146163c3ddc1704bf18bb2be8d90ae4731689f9934a51b291f606"
    }
  }
  expect_failures = [var.images]
}

run "withdrawn_dssl_control_portal_b4733e7_89fbe7ff_is_refused" {
  command = plan
  variables {
    images = {
      control_portal = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-control/portal@sha256:89fbe7ffef20081844741e441cc535cd728971d4e78465f8e4cd83a4ad925f4c"
    }
  }
  expect_failures = [var.images]
}

run "withdrawn_dssl_docs_api_0fdb7af_5774e55e_is_refused" {
  command = plan
  variables {
    images = {
      docs_api = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-docs/api@sha256:5774e55e1eca355306742909be1de05d79bfeeeb2dd3eab2e8f7748527d4af83"
    }
  }
  expect_failures = [var.images]
}

run "withdrawn_dssl_docs_web_0fdb7af_f76af7eb_is_refused" {
  command = plan
  variables {
    images = {
      docs_web = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-docs/web@sha256:f76af7ebecb509b0b138bfc2575b82d77ead4f255c4c20fe3d4a001ebde375e5"
    }
  }
  expect_failures = [var.images]
}

run "withdrawn_dssl_docs_migrate_0fdb7af_be45ad72_is_refused" {
  command = plan
  variables {
    images = {
      docs_migrate = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-docs/migrate@sha256:be45ad728b7792ee82e821f6f95a7af5dba0ab7a9caf7e0b7b0fa22374621daf"
    }
  }
  expect_failures = [var.images]
}

run "withdrawn_dssl_work_api_b7764d1_870b9c11_is_refused" {
  command = plan
  variables {
    images = {
      work_api = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-work/api@sha256:870b9c112c4ab54d214eff4ca7f031e68a5f9088c3d9b6b9f0cf96ecb29c8121"
    }
  }
  expect_failures = [var.images]
}

run "withdrawn_dssl_work_admin_b7764d1_a434bb70_is_refused" {
  command = plan
  variables {
    images = {
      work_admin = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-work/admin@sha256:a434bb70e8d53de259e442fbccc99b4c9a39964c7e0a5b39036c2f648d769bad"
    }
  }
  expect_failures = [var.images]
}

run "withdrawn_dssl_work_migrate_b7764d1_aa317504_is_refused" {
  command = plan
  variables {
    images = {
      work_migrate = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-work/migrate@sha256:aa31750479bb036c7806430de6182b96ef6c4185b11298c3fe901799522669c2"
    }
  }
  expect_failures = [var.images]
}

run "withdrawn_dssl_school_api_d581fd2_49d06d95_is_refused" {
  command = plan
  variables {
    images = {
      school_api = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-school/api@sha256:49d06d959b29b1719113635279b1c9b7ca7511198b8a51615f9291f9ba53af58"
    }
  }
  expect_failures = [var.images]
}

run "withdrawn_dssl_school_admin_d581fd2_97802a3b_is_refused" {
  command = plan
  variables {
    images = {
      school_admin = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-school/admin@sha256:97802a3b5c85001649ee6b63d60ebf01a6590df6e46c0dfd228e85fac2e4aa52"
    }
  }
  expect_failures = [var.images]
}

run "withdrawn_dssl_school_migrate_d581fd2_f5ba2308_is_refused" {
  command = plan
  variables {
    images = {
      school_migrate = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-school/migrate@sha256:f5ba23089fdb2f280cd5b786e5ec36212741c41584fc17f65b2f2936c29daca1"
    }
  }
  expect_failures = [var.images]
}

run "withdrawn_dssl_identity_api_b770a4e_b00b7372_is_refused" {
  command = plan
  variables {
    images = {
      identity_api = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-identity/api@sha256:b00b7372d6e705f17faa5929b8e0d19d6471b659883fcd1fafccd7b6f38e6b52"
    }
  }
  expect_failures = [var.images]
}

run "withdrawn_dssl_identity_migrate_b770a4e_47a71abb_is_refused" {
  command = plan
  variables {
    images = {
      identity_migrate = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-identity/migrate@sha256:47a71abbebc1b7dfef95d9d12f4d316173b20b66c91404bf57fd20d85f381f16"
    }
  }
  expect_failures = [var.images]
}

run "withdrawn_dssl_control_api_3fe205f_5691aa7a_is_refused" {
  command = plan
  variables {
    images = {
      control_api = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-control/api@sha256:5691aa7a9fee50d33c514059652ba1ab3208cdcf6cb0e533f40b8ab2ed8ad691"
    }
  }
  expect_failures = [var.images]
}

run "withdrawn_dssl_control_migrate_3fe205f_41602911_is_refused" {
  command = plan
  variables {
    images = {
      control_migrate = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-control/migrate@sha256:4160291176fe5bc70d8d6a6a5bc063251e0e710310fd0da36818e145c4f77244"
    }
  }
  expect_failures = [var.images]
}

run "withdrawn_dssl_control_portal_3fe205f_c7edbc9a_is_refused" {
  command = plan
  variables {
    images = {
      control_portal = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-control/portal@sha256:c7edbc9a3e51f8554d7b93502b299d6ee626a2faf864d56ba7d579c9f8b2b985"
    }
  }
  expect_failures = [var.images]
}

run "withdrawn_dssl_work_api_346ca8b_ff872236_is_refused" {
  command = plan
  variables {
    images = {
      work_api = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-work/api@sha256:ff8722364227afc8446f04dc96591cc02da652336d6db7b42d9ee94efccb59d3"
    }
  }
  expect_failures = [var.images]
}

run "withdrawn_dssl_work_admin_346ca8b_c80ca3d4_is_refused" {
  command = plan
  variables {
    images = {
      work_admin = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-work/admin@sha256:c80ca3d422461ae97f7e53132c61ac858ecc75303a2fbc229183022c10182af0"
    }
  }
  expect_failures = [var.images]
}

run "withdrawn_dssl_work_migrate_346ca8b_45480160_is_refused" {
  command = plan
  variables {
    images = {
      work_migrate = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-work/migrate@sha256:45480160eea07234c925056c1056e561fdb0cf210252775dc108e9f6665ac832"
    }
  }
  expect_failures = [var.images]
}

run "withdrawn_dssl_identity_api_02e8463_bfcc55a6_is_refused" {
  command = plan
  variables {
    images = {
      identity_api = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-identity/api@sha256:bfcc55a68320c414696ae0f8bd2f45fb7e9edea22d6cc2b7c2e47219405cd9f6"
    }
  }
  expect_failures = [var.images]
}

run "withdrawn_dssl_identity_migrate_02e8463_34e0d9a3_is_refused" {
  command = plan
  variables {
    images = {
      identity_migrate = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-identity/migrate@sha256:34e0d9a3d813e7bfcdfeb0a85d99714334797bd72146165c8a7db4e02b6dbd1e"
    }
  }
  expect_failures = [var.images]
}

run "withdrawn_dssl_control_api_4bdcf7a_e1371aeb_is_refused" {
  command = plan
  variables {
    images = {
      control_api = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-control/api@sha256:e1371aeba6c5a3c06fc8845a827bd699acc40af7a893daba70f31b14b0202fd0"
    }
  }
  expect_failures = [var.images]
}

run "withdrawn_dssl_control_migrate_4bdcf7a_ce0cbec2_is_refused" {
  command = plan
  variables {
    images = {
      control_migrate = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-control/migrate@sha256:ce0cbec22cdefc8d715bb68be3bb6b17da4c4fd7107371a00cc604c92ab1e05d"
    }
  }
  expect_failures = [var.images]
}

run "withdrawn_dssl_control_portal_4bdcf7a_8f5b8d26_is_refused" {
  command = plan
  variables {
    images = {
      control_portal = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-control/portal@sha256:8f5b8d26169840773405ac02e7e45d4e9708d523b0c7e0d9b84d3b0aa3e89029"
    }
  }
  expect_failures = [var.images]
}

run "withdrawn_dssl_docs_api_12b6e07_5ca41c56_is_refused" {
  command = plan
  variables {
    images = {
      docs_api = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-docs/api@sha256:5ca41c5687760564e2476fa2d78a88fd8b12d06859bc8e007d9bf02871661411"
    }
  }
  expect_failures = [var.images]
}

run "withdrawn_dssl_docs_web_12b6e07_1ef0a9ec_is_refused" {
  command = plan
  variables {
    images = {
      docs_web = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-docs/web@sha256:1ef0a9ec86e53a9e01e6c0423289f32c51db3689929c4278eef77e04634f87ad"
    }
  }
  expect_failures = [var.images]
}

run "withdrawn_dssl_docs_migrate_12b6e07_0b224ce0_is_refused" {
  command = plan
  variables {
    images = {
      docs_migrate = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-docs/migrate@sha256:0b224ce02da77fecc58639632b00ea788d72e9150a09d610f1c78ddbcfc59ba6"
    }
  }
  expect_failures = [var.images]
}

run "withdrawn_dssl_work_api_ba47826_88c78d11_is_refused" {
  command = plan
  variables {
    images = {
      work_api = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-work/api@sha256:88c78d11338044492b2801bf82e70747e61b41dc8ff086c02f217aa241b008b5"
    }
  }
  expect_failures = [var.images]
}

run "withdrawn_dssl_work_migrate_ba47826_78cbb750_is_refused" {
  command = plan
  variables {
    images = {
      work_migrate = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-work/migrate@sha256:78cbb75055223d44725aa17b24bde7ed36d8019f86087b2489c6c646b03c8635"
    }
  }
  expect_failures = [var.images]
}

run "withdrawn_dssl_work_admin_ba47826_6f4bee3a_is_refused" {
  command = plan
  variables {
    images = {
      work_admin = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-work/admin@sha256:6f4bee3aa3b90cb8fafe78d10fe72e24e2a9f9a2dfe1c3f3806d331d61d06f09"
    }
  }
  expect_failures = [var.images]
}

run "withdrawn_dssl_work_api_a01a663_d503fbb7_is_refused" {
  command = plan
  variables {
    images = {
      work_api = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-work/api@sha256:d503fbb759210fbb2e9776849324dabf6c95b464adf42fd51ca8f64bfe71042e"
    }
  }
  expect_failures = [var.images]
}

run "withdrawn_dssl_work_admin_a01a663_65d3d3b9_is_refused" {
  command = plan
  variables {
    images = {
      work_admin = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-work/admin@sha256:65d3d3b9e6cf4470585aded5d42d98bd7376e752a2494f35e36619d4064a32e1"
    }
  }
  expect_failures = [var.images]
}

run "withdrawn_dssl_school_api_7106ec9_112eb226_is_refused" {
  command = plan
  variables {
    images = {
      school_api = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-school/api@sha256:112eb2268fca80c86965bb976d3ea226119020471555cfff64707a83c3d53b24"
    }
  }
  expect_failures = [var.images]
}

run "withdrawn_dssl_school_admin_7106ec9_4f215b1e_is_refused" {
  command = plan
  variables {
    images = {
      school_admin = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-school/admin@sha256:4f215b1e6e1688bfefb39d4419c950863e6d07644e4746f1b8e4f012b9922d6b"
    }
  }
  expect_failures = [var.images]
}

run "withdrawn_dssl_school_migrate_46940f2_a41c55e4_is_refused" {
  command = plan
  variables {
    images = {
      school_migrate = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-school/migrate@sha256:a41c55e467ae26e795bdecf778692e3b7d4bf7a6532ec72b43ca8b28e19d13a3"
    }
  }
  expect_failures = [var.images]
}

run "withdrawn_dssl_identity_api_24f8650_17bf77be_is_refused" {
  command = plan
  variables {
    images = {
      identity_api = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-identity/api@sha256:17bf77be09339057cfd594921b35d495509133d9be4c429525db732d7363a806"
    }
  }
  expect_failures = [var.images]
}

run "withdrawn_dssl_school_api_e587509_15353fbb_is_refused" {
  command = plan
  variables {
    images = {
      school_api = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-school/api@sha256:15353fbbafe3503bf3c51af8a4753d74f22a1e835ff7b7f3e98881b2b5f1cd96"
    }
  }
  expect_failures = [var.images]
}

run "withdrawn_dssl_school_admin_e587509_c6b8df01_is_refused" {
  command = plan
  variables {
    images = {
      school_admin = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-school/admin@sha256:c6b8df0147cbf5e03185b4d4e7015455c5c3f06171d58128d8d63c34856efdf6"
    }
  }
  expect_failures = [var.images]
}

run "withdrawn_dssl_work_api_e777115_6e743198_is_refused" {
  command = plan
  variables {
    images = {
      work_api = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-work/api@sha256:6e7431982263deadf8d30ec8c5ed2e77f1aa09d11eb977da00b5769987dcca82"
    }
  }
  expect_failures = [var.images]
}

run "withdrawn_dssl_work_admin_e777115_75e858dd_is_refused" {
  command = plan
  variables {
    images = {
      work_admin = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-work/admin@sha256:75e858ddaaf8e12d1fea531e873d534b743e0b7626f9459e1798ed7cf2a371d8"
    }
  }
  expect_failures = [var.images]
}

run "withdrawn_dssl_docs_api_4f7cb2e_1cb99628_is_refused" {
  command = plan
  variables {
    images = {
      docs_api = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-docs/api@sha256:1cb99628fec9d90d6c4550ee13feb5823b46c7649534f39806029267dc172921"
    }
  }
  expect_failures = [var.images]
}

run "withdrawn_dssl_docs_web_4f7cb2e_1cf57420_is_refused" {
  command = plan
  variables {
    images = {
      docs_web = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-docs/web@sha256:1cf57420d86e81cd81efdc6f7e2008b38bced22c35982d2960a7f3840c9221f3"
    }
  }
  expect_failures = [var.images]
}

run "withdrawn_dssl_school_api_87f4936_6c36e786_is_refused" {
  command = plan
  variables {
    images = {
      school_api = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-school/api@sha256:6c36e786398970b605eaf3f2ecde152e5856f59a5a9f7b0090cf522f4468a15f"
    }
  }
  expect_failures = [var.images]
}

run "withdrawn_dssl_school_admin_87f4936_bfd3cae5_is_refused" {
  command = plan
  variables {
    images = {
      school_admin = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-school/admin@sha256:bfd3cae55230a7d892c4c623f8d9f293a9a8f9c184e7929d8081701afffed492"
    }
  }
  expect_failures = [var.images]
}

run "withdrawn_dssl_school_migrate_87f4936_fa6a7307_is_refused" {
  command = plan
  variables {
    images = {
      school_migrate = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-school/migrate@sha256:fa6a7307b59ff0ed0d840b97fe954820b7a72f3dd554054282c624e2fad9ded1"
    }
  }
  expect_failures = [var.images]
}

# Matched by digest, not path: a withdrawn digest under another repository name is still refused.
run "a_withdrawn_digest_under_another_repository_is_refused" {
  command = plan
  variables {
    images = {
      school_api = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-school/api@sha256:39a89a6fa02c556a7c135c6b5fd801ba563c0bc62883ab2f8cd863db929e3d2e"
    }
  }
  expect_failures = [var.images]
}

# The list is exactly the 101 withdrawn digests (12 before 2 Dec 2026, plus the 89 D-SSL ones), so an edit to it is a reviewed, tested change.
run "the_withdrawn_list_is_the_101_known_digests" {
  command = plan
  assert {
    condition     = length(local.withdrawn_image_digests) == 101
    error_message = "withdrawn-images.tf changed: update this count and add a refusal run for each new digest."
  }
}

run "an_image_tag_is_refused" {
  command = plan
  variables {
    images = { work_api = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-work/api:latest" }
  }
  expect_failures = [var.images]
}

run "the_api_image_is_refused_as_the_docs_migration_image" {
  command = plan
  variables {
    images = { docs_migrate = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-docs/api@sha256:7777777777777777777777777777777777777777777777777777777777777777" }
  }
  expect_failures = [var.images]
}

run "the_whole_internet_is_not_an_operator_network" {
  command = plan
  variables {
    operator_cidrs = ["0.0.0.0/0"]
  }
  expect_failures = [var.operator_cidrs]
}

run "more_operator_ranges_than_an_alb_rule_holds_are_refused" {
  command = plan
  variables {
    operator_cidrs = ["198.51.100.0/26", "198.51.100.64/26", "198.51.100.128/26", "198.51.100.192/26"]
  }
  expect_failures = [var.operator_cidrs]
}

run "a_private_key_is_refused_where_public_keys_go" {
  command = plan
  variables {
    identity_public_keys = "[{\"kid\":\"k\",\"publicKey\":\"-----BEGIN PRIVATE KEY-----\"}]"
  }
  expect_failures = [var.identity_public_keys]
}

run "docs_production_network_is_not_reused" {
  command = plan
  variables {
    vpc_cidr = "10.121.0.0/16"
  }
  expect_failures = [var.vpc_cidr]
}

run "docs_runs_in_a_session_with_its_bucket_bundles_and_tasks" {
  command = plan

  variables {
    edge_enabled     = true
    services_enabled = true
    hosts = {
      identity    = "id.test.munaxa.com"
      control_api = "control-api.test.munaxa.com"
      operator    = "operator.test.munaxa.com"
      work        = "work.test.munaxa.com"
      school      = "school.test.munaxa.com"
      docs        = "docs.test.munaxa.com"
    }
    postgres_image   = "public.ecr.aws/docker/library/postgres@sha256:2222222222222222222222222222222222222222222222222222222222222222"
    docs_redis_image = "public.ecr.aws/docker/library/redis@sha256:3333333333333333333333333333333333333333333333333333333333333333"
    images = {
      docs_api       = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-docs/api@sha256:4444444444444444444444444444444444444444444444444444444444444444"
      docs_web       = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-docs/web@sha256:5555555555555555555555555555555555555555555555555555555555555555"
      docs_antivirus = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-docs/antivirus@sha256:6666666666666666666666666666666666666666666666666666666666666666"
      docs_migrate   = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-docs/migrate@sha256:7777777777777777777777777777777777777777777777777777777777777777"
    }
  }

  assert {
    condition     = length(module.docs_api) == 1 && length(module.docs_web) == 1 && length(module.docs_scanner) == 1
    error_message = "Docs runs its API, web and scanner in a session."
  }
  assert {
    condition     = length(aws_secretsmanager_secret.service) == 11 && contains(keys(aws_secretsmanager_secret.service), "docs-operator") && contains(keys(aws_secretsmanager_secret.service), "docs-migrate")
    error_message = "Docs gets its app, operator and migration bundles."
  }
  assert {
    condition     = length(module.docs_migrate) == 1 && module.docs_migrate[0].service_name == null
    error_message = "docs-migrate is registered as a one-off task definition, never a service, even in a session."
  }
  assert {
    condition     = length(aws_s3_bucket.files) == 3 && aws_s3_bucket.files["docs"].bucket == "munaxa-nonprod-docs-files-229251310592"
    error_message = "Docs gets its own bucket, never a munaxa-docs* name."
  }
  assert {
    condition     = length(aws_ecs_task_definition.docs_db_admin) == 1 && length(aws_ecs_task_definition.docs_provision) == 1
    error_message = "The Docs database bootstrap and provisioning tasks are registered."
  }
  assert {
    condition     = strcontains(aws_vpc_endpoint.s3.policy, "munaxa-nonprod-docs-files-229251310592") && strcontains(aws_vpc_endpoint.s3.policy, "munaxa-nonprod-school-files-229251310592") && strcontains(aws_vpc_endpoint.s3.policy, "munaxa-nonprod-work-files-229251310592")
    error_message = "The S3 gateway endpoint admits every file bucket."
  }
}

run "without_a_docs_host_there_is_no_docs" {
  command = plan

  assert {
    condition     = length(module.docs_api) == 0 && length(module.docs_migrate) == 0 && length(aws_s3_bucket.files) == 2 && length(aws_iam_role.docs_db_admin_execution) == 0
    error_message = "Docs exists only where hosts.docs is set (not in prod)."
  }
  assert {
    condition     = length([for k in keys(aws_secretsmanager_secret.service) : k if startswith(k, "docs")]) == 0
    error_message = "L-5: without hosts.docs there is no Docs bundle at all, docs-migrate included: nothing migration-only is left behind."
  }
}

run "the_control_api_host_forwards_only_its_public_surface" {
  command = plan

  variables {
    edge_enabled     = true
    services_enabled = true
    operator_access  = { team_domain = "https://munaxa-test.cloudflareaccess.com", audience = "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa" }
    images = {
      control_api = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-control/api@sha256:bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb"
    }
  }

  assert {
    condition     = length(aws_lb_listener_rule.control_api_refused) == 1 && aws_lb_listener_rule.control_api_refused[0].priority == 21
    error_message = "Anything the allow rule does not forward on the Control API host is refused, in any case."
  }
  assert {
    condition     = length(module.control_api[0].listener_rule_paths["20"]) == 3 && !contains(module.control_api[0].listener_rule_paths["20"], "/*")
    error_message = "The Control API host forwards only /api/v1/products/*, /api/v1/licensing/* and /health/*."
  }
}

# Phase 6 (Agent 5): the AWS-side backstop stops Testing without GitHub, and only Testing.
run "nonprod_has_an_aws_side_backstop" {
  command = plan

  variables {
    session_backstop_schedule = "cron(0 21 * * ? *)"
  }

  assert {
    condition     = length(aws_scheduler_schedule.stop_database) == 1 && length(aws_scheduler_schedule.scale_in) == 10
    error_message = "Nonprod stops its database and scales in every service from EventBridge Scheduler."
  }
  assert {
    condition     = aws_scheduler_schedule.stop_database[0].target[0].arn == "arn:aws:scheduler:::aws-sdk:rds:stopDBInstance" && jsondecode(aws_scheduler_schedule.stop_database[0].target[0].input).DbInstanceIdentifier == "munaxa-nonprod-pg"
    error_message = "The database schedule calls rds:StopDBInstance on munaxa-nonprod-pg."
  }
  assert {
    condition = alltrue([for k, s in aws_scheduler_schedule.scale_in :
      s.target[0].arn == "arn:aws:scheduler:::aws-sdk:ecs:updateService" && jsondecode(s.target[0].input).DesiredCount == 0 && jsondecode(s.target[0].input).Cluster == "munaxa-nonprod"
    ])
    error_message = "Every service schedule sets desired count 0 in the nonprod cluster."
  }
  assert {
    condition     = aws_iam_role.session_backstop[0].permissions_boundary == "arn:aws:iam::229251310592:policy/munaxa-shared/munaxa-shared-workload-boundary" && aws_scheduler_schedule.stop_database[0].schedule_expression_timezone == "UTC"
    error_message = "The backstop role carries the nonprod workload boundary; schedules run in UTC."
  }
}

# The policy names the database and cluster ARNs; give them values at plan time.
run "the_backstop_role_can_only_stop_and_scale_in" {
  command = plan

  variables {
    session_backstop_schedule = "cron(0 21 * * ? *)"
  }

  override_resource {
    target          = aws_db_instance.main
    override_during = plan
    values = {
      arn                = "arn:aws:rds:eu-central-1:229251310592:db:munaxa-nonprod-pg"
      identifier         = "munaxa-nonprod-pg"
      address            = "munaxa-nonprod-pg.example.eu-central-1.rds.amazonaws.com"
      port               = 5432
      master_user_secret = [{ secret_arn = "arn:aws:secretsmanager:eu-central-1:229251310592:secret:rds!db-mock", kms_key_id = "mock", secret_status = "active" }]
    }
  }
  override_resource {
    target          = aws_ecs_cluster.main
    override_during = plan
    values          = { arn = "arn:aws:ecs:eu-central-1:229251310592:cluster/munaxa-nonprod" }
  }
  override_resource {
    target          = aws_iam_role.session_backstop[0]
    override_during = plan
    values          = { id = "munaxa-nonprod-session-backstop", arn = "arn:aws:iam::229251310592:role/munaxa-shared/munaxa-nonprod-session-backstop" }
  }

  assert {
    condition = alltrue([for s in jsondecode(aws_iam_role_policy.session_backstop[0].policy).Statement :
      s.Effect == "Allow" && contains(["rds:StopDBInstance", "ecs:UpdateService"], s.Action)
    ])
    error_message = "The backstop role can only stop the database and update services."
  }
  assert {
    condition     = jsondecode(aws_iam_role_policy.session_backstop[0].policy).Statement[0].Resource == "arn:aws:rds:eu-central-1:229251310592:db:munaxa-nonprod-pg" && jsondecode(aws_iam_role_policy.session_backstop[0].policy).Statement[1].Resource == "arn:aws:ecs:eu-central-1:229251310592:service/munaxa-nonprod/*"
    error_message = "Only the nonprod database and the nonprod cluster's services."
  }
}

# D-4 = B (phase 7): the backstop is off unless the separate post-G3 apply sets the schedule.
run "an_empty_schedule_turns_the_backstop_off" {
  command = plan

  variables {
    session_backstop_schedule = ""
  }

  assert {
    condition     = length(aws_scheduler_schedule.stop_database) == 0 && length(aws_scheduler_schedule.scale_in) == 0 && length(aws_iam_role.session_backstop) == 0
    error_message = "An empty schedule turns the backstop off."
  }
}

# Nonprod readiness (6 Nov 2026): the backstop's AWS-side inputs, checked before the apply. The G3
# recovery showed that a mocked plan misses what AWS validates only on the call (an EC2 description
# character, a tag-less AWS managed key). Scheduler validates names and descriptions at creation and
# the target input never (it fails on every run), so these pin what can be pinned offline: the
# documented CreateSchedule and RetryPolicy constraints, the exact target input keys, and that every
# service the nonprod environment runs is covered.
run "the_backstop_schedules_fit_what_scheduler_accepts" {
  command = plan

  variables {
    session_backstop_schedule = "cron(0 21 * * ? *)"
    # envs/nonprod.tfvars desired_counts: every service Testing can run, Docs included.
    desired_counts = {
      identity   = 1, control-api = 1, control-portal = 1, work-api = 1, work-admin = 1,
      school-api = 1, school-admin = 1, docs-api = 1, docs-web = 1, docs-scanner = 1,
    }
  }

  assert {
    condition     = length(setsubtract(keys(var.desired_counts), keys(aws_scheduler_schedule.scale_in))) == 0
    error_message = "Every service nonprod can run has a scale-in schedule."
  }
  assert {
    condition = alltrue([for s in concat(values(aws_scheduler_schedule.scale_in), aws_scheduler_schedule.stop_database) :
      length(s.name) <= 64 && can(regex("^[0-9a-zA-Z_.-]+$", s.name)) && startswith(s.name, "munaxa-nonprod-backstop-")
    ])
    error_message = "Schedule names: at most 64 of [0-9a-zA-Z-_.] (CreateSchedule), and inside the deployer's munaxa-nonprod-* allow."
  }
  assert {
    condition = alltrue([for s in concat(values(aws_scheduler_schedule.scale_in), aws_scheduler_schedule.stop_database) :
      length(s.description) <= 512 && !strcontains(s.description, "\u2014") && !strcontains(s.description, "'")
    ])
    error_message = "Descriptions: at most 512 characters, no em dash, no apostrophe."
  }
  assert {
    condition = alltrue([for s in concat(values(aws_scheduler_schedule.scale_in), aws_scheduler_schedule.stop_database) :
      s.schedule_expression == "cron(0 21 * * ? *)" && s.schedule_expression_timezone == "UTC" && s.state != "DISABLED" &&
      s.flexible_time_window[0].mode == "OFF" &&
      s.target[0].retry_policy[0].maximum_retry_attempts >= 0 && s.target[0].retry_policy[0].maximum_retry_attempts <= 185 &&
      s.target[0].retry_policy[0].maximum_event_age_in_seconds >= 60 && s.target[0].retry_policy[0].maximum_event_age_in_seconds <= 86400
    ])
    error_message = "Every schedule: daily 21:00 UTC, never disabled, no flexible window, retry policy inside the RetryPolicy ranges."
  }
  assert {
    condition     = keys(jsondecode(aws_scheduler_schedule.stop_database[0].target[0].input)) == ["DbInstanceIdentifier"]
    error_message = "The database schedule's input holds the instance identifier and nothing else."
  }
  assert {
    condition = alltrue([for k, s in aws_scheduler_schedule.scale_in :
      keys(jsondecode(s.target[0].input)) == ["Cluster", "DesiredCount", "Service"] && jsondecode(s.target[0].input).Service == k
    ])
    error_message = "Each service schedule's input holds the cluster, its own service and desired count 0, nothing else."
  }
  assert {
    condition     = jsondecode(aws_iam_role.session_backstop[0].assume_role_policy).Statement[0].Principal.Service == "scheduler.amazonaws.com" && length(jsondecode(aws_iam_role.session_backstop[0].assume_role_policy).Statement) == 1 && jsondecode(aws_iam_role.session_backstop[0].assume_role_policy).Statement[0].Condition.StringEquals["aws:SourceAccount"] == "229251310592"
    error_message = "Only EventBridge Scheduler of this account can assume the backstop role."
  }
  assert {
    condition     = aws_iam_role.session_backstop[0].name == "munaxa-nonprod-session-backstop" && aws_iam_role.session_backstop[0].path == "/munaxa-shared/"
    error_message = "The backstop role's name and path are inside the deployer's role/munaxa-shared/munaxa-nonprod-* allow."
  }
}

run "identity_without_its_valkey_sidecar_is_refused_in_a_session" {
  command = plan
  variables {
    services_enabled = true
    valkey_image     = ""
    images = {
      identity_api = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-identity/api@sha256:aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"
    }
  }
  expect_failures = [var.identity_cache] # the store rule lives on identity_cache (validations may not form a cycle)
}

run "identity_signing_kid_must_be_a_published_key" {
  command = plan
  variables {
    services_enabled     = true
    identity_signing_kid = "identity-other"
    images = {
      identity_api = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-identity/api@sha256:aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"
    }
  }
  expect_failures = [var.identity_signing_kid]
}

run "control_in_a_session_needs_its_licence_key_and_operators" {
  command = plan
  variables {
    services_enabled           = true
    operator_access            = { team_domain = "https://munaxa-test.cloudflareaccess.com", audience = "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa" }
    control_licence_public_key = ""
    images = {
      control_api = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-control/api@sha256:bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb"
    }
  }
  expect_failures = [var.control_licence_public_key]
}

run "control_images_with_services_off_create_the_licence_key_first" {
  command = plan
  variables {
    services_enabled           = false
    operator_access            = { team_domain = "https://munaxa-test.cloudflareaccess.com", audience = "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa" }
    control_licence_public_key = ""
    control_licence_kid        = ""
    images = {
      control_api = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-control/api@sha256:bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb"
    }
  }
  assert {
    condition     = length(aws_kms_key.licence) == 1 && length(module.control_api) == 1
    error_message = "Step one of the Control bring-up: the licence key exists before any Control task runs."
  }
}

run "work_in_a_session_needs_identity_public_keys" {
  command = plan
  variables {
    services_enabled     = true
    identity_public_keys = "[]"
    images = {
      work_api = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-work/api@sha256:eeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeee"
    }
  }
  expect_failures = [var.identity_public_keys]
}

run "the_first_session_runs_control_at_zero_until_the_operator_ids_exist" {
  command = plan
  variables {
    services_enabled                 = true
    operator_access                  = { team_domain = "https://munaxa-test.cloudflareaccess.com", audience = "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa" }
    control_operator_organisation_id = ""
    control_operator_subjects        = []
    desired_counts = {
      identity   = 1, control-api = 0, control-portal = 0, work-api = 1, work-admin = 1
      school-api = 1, school-admin = 1, docs-api = 1, docs-web = 1, docs-scanner = 1
    }
    images = {
      control_api = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-control/api@sha256:bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb"
    }
  }
  assert {
    condition     = length(module.control_api) == 1
    error_message = "control-api is defined and can run at zero tasks while the operator ids are pending."
  }
}

run "prod_never_gets_the_backstop" {
  command = plan

  variables {
    environment               = "prod"
    session_backstop_schedule = "cron(0 21 * * ? *)"
    valkey_image              = "" # production never has the sidecar (variables.tf)
  }

  assert {
    condition     = length(aws_scheduler_schedule.stop_database) == 0 && length(aws_scheduler_schedule.scale_in) == 0 && length(aws_iam_role.session_backstop) == 0
    error_message = "Production never gets the Testing backstop, whatever the schedule says."
  }
}

# Config A1 (2026-11-09 report identity-config-a1-preparation): the first Testing deployment is
# Identity only, in an environment that sets hosts.docs. postgres_image is set for the products'
# db-admin, which must not also register Docs' db-admin task definition.
# DC-01: the Docs migration path (report 2026-11-11-docs-migration-path). docs-migrate is the
# munaxa-docs `migrate` image as a one-off task: its own execution role, log group and security
# group; DATABASE_MIGRATION_URL only through ECS secrets from <env>/docs-migrate; no task role.
run "docs_migrate_runs_the_migration_image_with_only_its_owner_url" {
  command = plan

  override_resource {
    target          = aws_secretsmanager_secret.service["docs-migrate"]
    override_during = plan
    values          = { arn = "arn:aws:secretsmanager:eu-central-1:229251310592:secret:munaxa-nonprod/docs-migrate-AbCdEf" }
  }
  override_resource {
    target          = aws_secretsmanager_secret.service["docs-api"]
    override_during = plan
    values          = { arn = "arn:aws:secretsmanager:eu-central-1:229251310592:secret:munaxa-nonprod/docs-api-GhIjKl" }
  }
  override_resource {
    target          = module.docs_migrate[0].aws_iam_role.execution
    override_during = plan
    values          = { arn = "arn:aws:iam::229251310592:role/munaxa-shared/munaxa-nonprod-docs-migrate-execution" }
  }
  override_resource {
    target          = module.docs_api[0].aws_iam_role.execution
    override_during = plan
    values          = { arn = "arn:aws:iam::229251310592:role/munaxa-shared/munaxa-nonprod-docs-api-execution" }
  }
  override_resource {
    target          = module.docs_migrate[0].aws_security_group.this
    override_during = plan
    values          = { id = "sg-0d0c5d0c5d0c5d0c5" }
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
    postgres_image     = "public.ecr.aws/docker/library/postgres@sha256:2222222222222222222222222222222222222222222222222222222222222222"
    docs_redis_image   = "public.ecr.aws/docker/library/redis@sha256:3333333333333333333333333333333333333333333333333333333333333333"
    secret_version_ids = { docs-migrate = "11111111-2222-3333-4444-555555555555" }
    images = {
      docs_api       = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-docs/api@sha256:4444444444444444444444444444444444444444444444444444444444444444"
      docs_web       = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-docs/web@sha256:5555555555555555555555555555555555555555555555555555555555555555"
      docs_antivirus = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-docs/antivirus@sha256:6666666666666666666666666666666666666666666666666666666666666666"
      docs_migrate   = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-docs/migrate@sha256:7777777777777777777777777777777777777777777777777777777777777777"
    }
  }

  assert {
    condition     = length(module.docs_migrate) == 1 && module.docs_migrate[0].service_name == null
    error_message = "docs-migrate is a task definition only: no ECS service, so it never runs on its own."
  }
  assert {
    condition = (
      jsondecode(module.docs_migrate[0].task_definition_container_definitions)[0].image == var.images.docs_migrate &&
      jsondecode(module.docs_migrate[0].task_definition_container_definitions)[0].image != var.images.docs_api
    )
    error_message = "docs-migrate runs the images.docs_migrate digest, not the API image."
  }
  assert {
    condition = jsondecode(module.docs_migrate[0].task_definition_container_definitions)[0].secrets == [{
      name      = "DATABASE_MIGRATION_URL"
      valueFrom = "arn:aws:secretsmanager:eu-central-1:229251310592:secret:munaxa-nonprod/docs-migrate-AbCdEf:DATABASE_MIGRATION_URL::11111111-2222-3333-4444-555555555555"
    }]
    error_message = "DATABASE_MIGRATION_URL is the one secret, from the docs-migrate bundle at its pinned version."
  }
  assert {
    condition = (
      { for e in jsondecode(module.docs_migrate[0].task_definition_container_definitions)[0].environment : e.name => e.value } == { NODE_ENV = "production", TENANT_SLUG = "munaxa-internal" } &&
      !strcontains(jsonencode(jsondecode(module.docs_migrate[0].task_definition_container_definitions)[0].environment), "postgres")
    )
    error_message = "The plain environment is NODE_ENV and the tenant slug: no URL, never the migration URL as plaintext."
  }
  assert {
    condition = alltrue([
      for k in ["docs-api", "docs-operator", "rds!", "DATABASE_URL\"", "TENANT_CATALOGUE", "EDMS_", "REDIS", "JWT_"] :
      !strcontains(module.docs_migrate[0].task_definition_container_definitions, k)
    ])
    error_message = "docs-migrate names no other bundle, no RDS master secret, no application role URL and no API secret."
  }
  assert {
    condition = (
      jsondecode(module.docs_migrate[0].task_definition_container_definitions)[0].readonlyRootFilesystem == true &&
      jsondecode(module.docs_migrate[0].task_definition_container_definitions)[0].linuxParameters.capabilities.drop == ["ALL"] &&
      !can(jsondecode(module.docs_migrate[0].task_definition_container_definitions)[0].portMappings) &&
      !can(jsondecode(module.docs_migrate[0].task_definition_container_definitions)[0].healthCheck) &&
      !can(jsondecode(module.docs_migrate[0].task_definition_container_definitions)[0].command)
    )
    error_message = "docs-migrate runs read-only with no capabilities, no port and no health check, with the image's own command."
  }
  assert {
    condition = module.docs_migrate[0].execution_role_grants == {
      image_repository_arn = "arn:aws:ecr:eu-central-1:229251310592:repository/munaxa-docs/migrate"
      log_group            = "/munaxa/nonprod/docs-migrate"
      secret_arn           = "arn:aws:secretsmanager:eu-central-1:229251310592:secret:munaxa-nonprod/docs-migrate-AbCdEf"
    }
    error_message = "The execution role pulls only munaxa-docs/migrate, writes only its own log group and reads only docs-migrate."
  }
  assert {
    condition     = module.docs_migrate[0].task_role_arn == null
    error_message = "docs-migrate has no task role: migrating calls no AWS API."
  }
  assert {
    condition = (
      module.docs_migrate[0].execution_role_arn != module.docs_api[0].execution_role_arn &&
      module.docs_api[0].execution_role_grants.secret_arn == "arn:aws:secretsmanager:eu-central-1:229251310592:secret:munaxa-nonprod/docs-api-GhIjKl"
    )
    error_message = "docs-migrate and docs-api have separate execution roles; the API's still reads only docs-api, never docs-migrate."
  }
  assert {
    condition     = !strcontains(module.docs_api[0].task_definition_container_definitions, "docs-migrate") && !strcontains(module.docs_api[0].task_definition_container_definitions, "DATABASE_MIGRATION_URL") && !strcontains(aws_ecs_task_definition.docs_provision[0].container_definitions, "docs-migrate")
    error_message = "Neither the API nor docs-provision can read the migration URL."
  }
  assert {
    condition     = output.run_task_network.docs_migrate_definition == "munaxa-nonprod-docs-migrate" && output.run_task_network.docs_migrate_group == module.docs_migrate[0].security_group_id
    error_message = "run_task_network names the docs-migrate definition and the group it runs with."
  }
  assert {
    condition     = length(module.docs_api) == 1 && module.docs_api[0].service_name == null && length(aws_ecs_task_definition.docs_provision) == 1
    error_message = "With services off, the API is registered but not running: nothing starts before the operator has run docs-migrate."
  }
}

# L-5 (report 2026-11-12-docs-migration-security-hardening): the owner credential is kept once, as
# docs-migrate's DATABASE_MIGRATION_URL. docs-db-admin sets edms_owner's password from that URL
# (scripts/docs-owner-password.sql, tested against PostgreSQL by docs-owner-password.test.mjs), at the
# same pinned version docs-migrate reads, and docs-operator no longer holds an owner password.
run "docs_db_admin_takes_the_owner_password_only_from_the_migration_url" {
  command = plan

  override_resource {
    target          = aws_db_instance.main
    override_during = plan
    values = {
      address            = "munaxa-test-pg.example.eu-central-1.rds.amazonaws.com"
      port               = 5432
      master_user_secret = [{ secret_arn = "arn:aws:secretsmanager:eu-central-1:229251310592:secret:rds!db-mock", kms_key_id = "mock", secret_status = "active" }]
    }
  }
  override_resource {
    target          = aws_secretsmanager_secret.service["docs-api"]
    override_during = plan
    values          = { arn = "arn:aws:secretsmanager:eu-central-1:229251310592:secret:munaxa-nonprod/docs-api-GhIjKl" }
  }
  override_resource {
    target          = aws_iam_role.docs_db_admin_execution[0]
    override_during = plan
    values          = { arn = "arn:aws:iam::229251310592:role/munaxa-shared/munaxa-nonprod-docs-db-admin-execution", id = "munaxa-nonprod-docs-db-admin-execution" }
  }

  override_resource {
    target          = aws_secretsmanager_secret.service["docs-migrate"]
    override_during = plan
    values          = { arn = "arn:aws:secretsmanager:eu-central-1:229251310592:secret:munaxa-nonprod/docs-migrate-AbCdEf" }
  }
  override_resource {
    target          = aws_secretsmanager_secret.service["docs-operator"]
    override_during = plan
    values          = { arn = "arn:aws:secretsmanager:eu-central-1:229251310592:secret:munaxa-nonprod/docs-operator-MnOpQr" }
  }
  override_resource {
    target          = aws_kms_key.data
    override_during = plan
    values          = { arn = "arn:aws:kms:eu-central-1:229251310592:key/00000000-0000-0000-0000-00000000da7a" }
  }
  override_resource {
    target          = aws_cloudwatch_log_group.ops
    override_during = plan
    values          = { arn = "arn:aws:logs:eu-central-1:229251310592:log-group:/munaxa/nonprod/ops" }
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
    postgres_image     = "public.ecr.aws/docker/library/postgres@sha256:2222222222222222222222222222222222222222222222222222222222222222"
    docs_redis_image   = "public.ecr.aws/docker/library/redis@sha256:3333333333333333333333333333333333333333333333333333333333333333"
    secret_version_ids = { docs-migrate = "11111111-2222-3333-4444-555555555555", docs-operator = "66666666-7777-8888-9999-000000000000" }
    images = {
      docs_api       = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-docs/api@sha256:4444444444444444444444444444444444444444444444444444444444444444"
      docs_web       = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-docs/web@sha256:5555555555555555555555555555555555555555555555555555555555555555"
      docs_antivirus = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-docs/antivirus@sha256:6666666666666666666666666666666666666666666666666666666666666666"
      docs_migrate   = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-docs/migrate@sha256:7777777777777777777777777777777777777777777777777777777777777777"
    }
  }

  assert {
    condition = { for s in jsondecode(aws_ecs_task_definition.docs_db_admin[0].container_definitions)[0].secrets : s.name => s.valueFrom if !startswith(s.name, "PG") } == {
      EDMS_APP_PASSWORD      = "arn:aws:secretsmanager:eu-central-1:229251310592:secret:munaxa-nonprod/docs-operator-MnOpQr:EDMS_APP_PASSWORD::66666666-7777-8888-9999-000000000000"
      EDMS_BACKUP_PASSWORD   = "arn:aws:secretsmanager:eu-central-1:229251310592:secret:munaxa-nonprod/docs-operator-MnOpQr:EDMS_BACKUP_PASSWORD::66666666-7777-8888-9999-000000000000"
      DATABASE_MIGRATION_URL = "arn:aws:secretsmanager:eu-central-1:229251310592:secret:munaxa-nonprod/docs-migrate-AbCdEf:DATABASE_MIGRATION_URL::11111111-2222-3333-4444-555555555555"
    }
    error_message = "docs-db-admin reads the app and backup passwords from docs-operator and the owner credential only as docs-migrate's URL, at the version docs-migrate is pinned to."
  }
  assert {
    condition = (
      !strcontains(aws_ecs_task_definition.docs_db_admin[0].container_definitions, "EDMS_OWNER_PASSWORD") &&
      strcontains(local.docs_dbadmin_sql, "\\getenv migration_url DATABASE_MIGRATION_URL") &&
      strcontains(local.docs_dbadmin_sql, "ALTER ROLE edms_owner PASSWORD :'owner_pw';") &&
      strcontains(local.docs_dbadmin_sql, "\\if :owner_url_ok") &&
      strcontains(local.docs_dbadmin_sql, "\\bind x:migration_url \\gset") &&
      # The URL is checked before any role statement, the cluster roles file included.
      strcontains(split("ALTER ROLE", local.docs_dbadmin_sql)[0], "\\endif") &&
      local.docs_operator_keys == ["EDMS_APP_PASSWORD", "EDMS_BACKUP_PASSWORD"]
    )
    error_message = "No second copy of the owner password: docs-operator has none, and db-admin derives it from the URL, refusing anything but edms_owner on the tenant database."
  }
  assert {
    condition = jsondecode(aws_iam_role_policy.docs_db_admin_execution[0].policy).Statement[0].Resource == [
      "arn:aws:secretsmanager:eu-central-1:229251310592:secret:rds!db-mock",
      "arn:aws:secretsmanager:eu-central-1:229251310592:secret:munaxa-nonprod/docs-operator-MnOpQr",
      "arn:aws:secretsmanager:eu-central-1:229251310592:secret:munaxa-nonprod/docs-migrate-AbCdEf",
    ]
    error_message = "docs-db-admin's execution role reads exactly the RDS master secret, docs-operator and docs-migrate."
  }
  assert {
    condition = (
      !strcontains(module.docs_api[0].task_definition_container_definitions, "docs-migrate") &&
      !strcontains(aws_ecs_task_definition.docs_provision[0].container_definitions, "docs-migrate") &&
      !strcontains(aws_ecs_task_definition.docs_provision[0].container_definitions, "docs-operator") &&
      jsondecode(module.docs_migrate[0].task_definition_container_definitions)[0].secrets[0].name == "DATABASE_MIGRATION_URL" &&
      length(jsondecode(module.docs_migrate[0].task_definition_container_definitions)[0].secrets) == 1
    )
    error_message = "The migration connection stays separate: the API and docs-provision never read docs-migrate or docs-operator; docs-migrate reads only its URL."
  }
}

run "docs_without_its_migration_image_is_not_defined" {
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
    edge_enabled     = true
    services_enabled = true
    postgres_image   = "public.ecr.aws/docker/library/postgres@sha256:2222222222222222222222222222222222222222222222222222222222222222"
    docs_redis_image = "public.ecr.aws/docker/library/redis@sha256:3333333333333333333333333333333333333333333333333333333333333333"
    images = {
      docs_api       = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-docs/api@sha256:4444444444444444444444444444444444444444444444444444444444444444"
      docs_web       = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-docs/web@sha256:5555555555555555555555555555555555555555555555555555555555555555"
      docs_antivirus = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-docs/antivirus@sha256:6666666666666666666666666666666666666666666666666666666666666666"
    }
  }

  assert {
    condition = (
      length(module.docs_api) == 0 && length(module.docs_web) == 0 && length(module.docs_migrate) == 0 &&
      length(aws_ecs_task_definition.docs_provision) == 0 && length(aws_ecs_task_definition.docs_db_admin) == 0
    )
    error_message = "Without images.docs_migrate no Docs service or task is registered: the API never exists without its migration path."
  }
  assert {
    condition     = length(aws_iam_role.docs_db_admin_execution) == 1 && contains(keys(aws_secretsmanager_secret.service), "docs-operator") && contains(keys(aws_secretsmanager_secret.service), "docs-api")
    error_message = "What follows hosts.docs alone (applied in G3) is unchanged."
  }
  assert {
    condition     = contains(keys(aws_secretsmanager_secret.service), "docs-migrate")
    error_message = "L-5: the docs-migrate bundle (the owner credential) follows hosts.docs, not the Docs images, so a missing or cleared image never deletes it."
  }
}

run "identity_only_config_a1_registers_identity_and_nothing_of_another_product" {
  command = plan

  variables {
    hosts = {
      identity    = "id.test.munaxa.com"
      control_api = "control-api.test.munaxa.com"
      operator    = "operator-test.munaxa.com"
      work        = "work.test.munaxa.com"
      school      = "school.test.munaxa.com"
      docs        = "docs.test.munaxa.com"
    }
    postgres_image        = "public.ecr.aws/docker/library/postgres@sha256:2222222222222222222222222222222222222222222222222222222222222222"
    docs_redis_image      = "public.ecr.aws/docker/library/redis@sha256:3333333333333333333333333333333333333333333333333333333333333333"
    db_bootstrap_products = ["identity"]
    images = {
      identity_api     = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-identity/api@sha256:aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"
      identity_migrate = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-identity/migrate@sha256:bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb"
    }
  }

  assert {
    condition     = length(module.identity) == 1 && keys(module.migrate) == ["identity"] && length(aws_ecs_task_definition.identity_bootstrap) == 1 && length(aws_ecs_task_definition.db_admin) == 1
    error_message = "Config A1 registers Identity, its migration, its bootstrap and db-admin."
  }
  assert {
    condition     = length(aws_ecs_task_definition.docs_db_admin) == 0 && length(aws_ecs_task_definition.docs_provision) == 0 && length(module.docs_api) == 0 && length(module.docs_migrate) == 0
    error_message = "Config A1 registers no Docs task definition, although postgres_image and hosts.docs are set."
  }
  assert {
    condition     = sort(keys(aws_secretsmanager_secret.service)) == sort(["docs-api", "docs-operator", "docs-migrate", "identity", "control-api", "identity-migrate", "control-migrate", "work-migrate", "school-migrate", "work-api", "school-api"])
    error_message = "Config A1's ten bundles, plus docs-migrate, which follows hosts.docs since L-5 (the one nonprod create of that change)."
  }
  assert {
    condition     = length(aws_iam_role.docs_db_admin_execution) == 1
    error_message = "The Docs db-admin execution role applied in G3 is kept (it follows hosts.docs)."
  }
  assert {
    condition     = length(module.control_api) == 0 && length(module.control_portal) == 0 && length(module.control_migrate) == 0 && length(aws_kms_key.licence) == 0
    error_message = "Config A1 has no Control resource and no licence key."
  }
  assert {
    condition     = length(module.work_api) == 0 && length(module.work_admin) == 0 && length(module.school_api) == 0 && length(module.school_admin) == 0 && length(aws_ecs_task_definition.school_provision) == 0
    error_message = "Config A1 has no Work or School resource."
  }
  assert {
    condition     = keys(local.routed_ports) == ["identity"] && module.identity[0].service_name == null
    error_message = "Only Identity is routed, and with services off no ECS service exists."
  }
  assert {
    condition     = length(aws_ecs_task_definition.identity_probe) == 0
    error_message = "Without a pinned probe (identity_probe_source) Config A1 registers no probe task definition."
  }
}

# The Identity session probe (identity-probe.tf, report 2026-11-11-identity-probe-task-definition):
# Config A1 plus a pinned probe adds exactly one task definition, which holds only the two operator
# fields of the one-run secret and no database credential, and adds no role, policy or group.
run "identity_probe_is_isolated_from_database_credentials" {
  command = plan

  override_resource {
    target          = aws_iam_role.identity_bootstrap_execution[0]
    override_during = plan
    values          = { arn = "arn:aws:iam::229251310592:role/munaxa-shared/munaxa-nonprod-identity-bootstrap-execution" }
  }
  override_resource {
    target          = module.identity[0].aws_security_group.this
    override_during = plan
    values          = { id = "sg-0123456789abcdef0" }
  }

  variables {
    hosts = {
      identity    = "id.test.munaxa.com"
      control_api = "control-api.test.munaxa.com"
      operator    = "operator-test.munaxa.com"
      work        = "work.test.munaxa.com"
      school      = "school.test.munaxa.com"
      docs        = "docs.test.munaxa.com"
    }
    postgres_image        = "public.ecr.aws/docker/library/postgres@sha256:2222222222222222222222222222222222222222222222222222222222222222"
    docs_redis_image      = "public.ecr.aws/docker/library/redis@sha256:3333333333333333333333333333333333333333333333333333333333333333"
    db_bootstrap_products = ["identity"]
    images = {
      identity_api     = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-identity/api@sha256:aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"
      identity_migrate = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-identity/migrate@sha256:bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb"
    }
    identity_probe_source = {
      commit = "0123456789abcdef0123456789abcdef01234567"
      sha256 = "0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef"
    }
    identity_probe_account = "operator"
  }

  assert {
    condition     = length(aws_ecs_task_definition.identity_probe) == 1 && aws_ecs_task_definition.identity_probe[0].family == "munaxa-nonprod-identity-probe"
    error_message = "A pinned probe registers one task definition, munaxa-nonprod-identity-probe."
  }
  assert {
    condition     = aws_ecs_task_definition.identity_probe[0].execution_role_arn == aws_iam_role.identity_bootstrap_execution[0].arn
    error_message = "The probe reuses the identity-bootstrap execution role."
  }
  assert {
    condition     = aws_ecs_task_definition.identity_probe[0].task_role_arn == null || aws_ecs_task_definition.identity_probe[0].task_role_arn == ""
    error_message = "The probe has no task role, so it holds no AWS credentials."
  }
  assert {
    condition     = length(aws_iam_role.identity_bootstrap_execution) == 1 && length(aws_iam_role_policy.identity_bootstrap_execution) == 1 && length(module.identity) == 1
    error_message = "The probe adds no role, policy or security group of its own."
  }
  assert {
    condition = (
      [for s in jsondecode(aws_ecs_task_definition.identity_probe[0].container_definitions)[0].secrets : s.name] == ["IDENTITY_OWNER_EMAIL", "IDENTITY_OWNER_PASSWORD"] &&
      alltrue([for s in jsondecode(aws_ecs_task_definition.identity_probe[0].container_definitions)[0].secrets : startswith(s.valueFrom, "arn:aws:secretsmanager:eu-central-1:229251310592:secret:munaxa-nonprod/identity-bootstrap:IDENTITY_OWNER_")])
    )
    error_message = "The probe's only secrets are the two operator fields of munaxa-nonprod/identity-bootstrap."
  }
  assert {
    condition = alltrue([
      # The secrets and the environment, not the loader text (which names the variables it deletes).
      for k in ["DATABASE_URL", "DIRECT_DATABASE_URL", "DATABASE_MIGRATION_URL", "MIGRATION", "rds!", "identity-migrate", "REDIS_PASSWORD", "PRIVATE KEY"] :
      !strcontains(jsonencode([jsondecode(aws_ecs_task_definition.identity_probe[0].container_definitions)[0].secrets, jsondecode(aws_ecs_task_definition.identity_probe[0].container_definitions)[0].environment]), k)
    ])
    error_message = "The probe's secrets and environment name no database URL, migrate bundle, RDS master secret, Redis password or private key."
  }
  assert {
    condition = (
      jsondecode(aws_ecs_task_definition.identity_probe[0].container_definitions)[0].readonlyRootFilesystem == true &&
      jsondecode(aws_ecs_task_definition.identity_probe[0].container_definitions)[0].image == var.images.identity_api &&
      jsondecode(aws_ecs_task_definition.identity_probe[0].container_definitions)[0].linuxParameters.capabilities.drop == ["ALL"]
    )
    error_message = "The probe runs the identity_api digest, with a read-only root filesystem and no capabilities."
  }
  assert {
    condition = (
      jsondecode(aws_ecs_task_definition.identity_probe[0].container_definitions)[0].logConfiguration.options["awslogs-group"] == "/munaxa/nonprod/ops" &&
      jsondecode(aws_ecs_task_definition.identity_probe[0].container_definitions)[0].logConfiguration.options["awslogs-stream-prefix"] == "identity-probe"
    )
    error_message = "The probe logs to the ops log group under the identity-probe prefix."
  }
  assert {
    condition = (
      { for e in jsondecode(aws_ecs_task_definition.identity_probe[0].container_definitions)[0].environment : e.name => e.value } == {
        NODE_ENV               = "production"
        PROBE_STAGE            = "probe"
        PROBE_COMMIT           = "0123456789abcdef0123456789abcdef01234567"
        PROBE_SHA256           = "0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef"
        PROBE_HOST             = "id.test.munaxa.com"
        PROBE_ISSUER           = "https://id.test.munaxa.com"
        PROBE_AUDIENCES        = "munaxa-work,munaxa-control"
        PROBE_ACCOUNT          = "operator"
        PROBE_ORGANISATION     = "munaxa-group"
        PROBE_SIGNING_KID      = "identity-test-2026-11"
        PROBE_PUBLIC_KEYS      = var.identity_public_keys
        PROBE_OPERATOR_HOST    = "operator-test.munaxa.com"
        PROBE_CONTROL_API_HOST = "control-api.test.munaxa.com"
        PROBE_UNKNOWN_HOST     = "unknown.test.munaxa.com"
      }
    )
    error_message = "The probe's environment is the public set only."
  }
  assert {
    condition = (
      slice(jsondecode(aws_ecs_task_definition.identity_probe[0].container_definitions)[0].command, 0, 3) == ["node", "--input-type=module", "-e"] &&
      strcontains(jsondecode(aws_ecs_task_definition.identity_probe[0].container_definitions)[0].command[3], "const COMMIT = '0123456789abcdef0123456789abcdef01234567';") &&
      strcontains(jsondecode(aws_ecs_task_definition.identity_probe[0].container_definitions)[0].command[3], "const SHA256 = '0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef';") &&
      !strcontains(jsondecode(aws_ecs_task_definition.identity_probe[0].container_definitions)[0].command[3], "__PROBE_") &&
      !strcontains(jsondecode(aws_ecs_task_definition.identity_probe[0].container_definitions)[0].command[3], "rejectUnauthorized")
    )
    error_message = "The probe command is the loader with the pin written in, and never turns certificate checking off."
  }
  assert {
    condition     = output.run_task_network.identity_probe_definition == "munaxa-nonprod-identity-probe" && output.run_task_network.identity_group == module.identity[0].security_group_id
    error_message = "run_task_network names the probe definition and the identity group it runs with."
  }
}

# BE-3/BE-4 (report 2026-11-14-identity-stage-e-blockers-remediation, files 03 and 04) and security
# review finding S-1 (file 06): the default throwaway mode has two containers. Only the non-essential
# throwaway-account container holds the identity-migrate owner URL; the probe container starts after
# it exits 0, holds no secret at all, and shares only the ephemeral hand-off volume.
run "identity_probe_throwaway_mode_keeps_the_owner_url_out_of_the_probe_container" {
  command = plan

  override_resource {
    target          = aws_iam_role.identity_bootstrap_execution[0]
    override_during = plan
    values          = { arn = "arn:aws:iam::229251310592:role/munaxa-shared/munaxa-nonprod-identity-bootstrap-execution" }
  }
  override_resource {
    target          = aws_secretsmanager_secret.service["identity-migrate"]
    override_during = plan
    values          = { arn = "arn:aws:secretsmanager:eu-central-1:229251310592:secret:munaxa-nonprod/identity-migrate-AbCdEf" }
  }

  variables {
    images = {
      identity_api     = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-identity/api@sha256:aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"
      identity_migrate = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-identity/migrate@sha256:bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb"
    }
    secret_version_ids = { identity-migrate = "a3cc6622-df66-4787-bae7-83ccfec56ff4" }
    identity_probe_source = {
      commit = "0123456789abcdef0123456789abcdef01234567"
      sha256 = "0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef"
    }
  }

  assert {
    condition     = [for c in jsondecode(aws_ecs_task_definition.identity_probe[0].container_definitions) : c.name] == ["throwaway-account", "identity-probe"]
    error_message = "Throwaway mode has the account container, then the probe container."
  }
  assert {
    condition = { for c in jsondecode(aws_ecs_task_definition.identity_probe[0].container_definitions) : c.name => c }["throwaway-account"].secrets == [{
      name      = "DIRECT_DATABASE_URL"
      valueFrom = "arn:aws:secretsmanager:eu-central-1:229251310592:secret:munaxa-nonprod/identity-migrate-AbCdEf:DATABASE_MIGRATION_URL::a3cc6622-df66-4787-bae7-83ccfec56ff4"
    }] && { for c in jsondecode(aws_ecs_task_definition.identity_probe[0].container_definitions) : c.name => c }["throwaway-account"].essential == false
    error_message = "The account container's one secret is the identity-migrate owner URL at its pinned version, and it is not essential."
  }
  assert {
    condition     = { for c in jsondecode(aws_ecs_task_definition.identity_probe[0].container_definitions) : c.name => c }["identity-probe"].secrets == [] && { for c in jsondecode(aws_ecs_task_definition.identity_probe[0].container_definitions) : c.name => c }["identity-probe"].essential == true
    error_message = "The probe container holds no secret at all."
  }
  assert {
    condition     = { for c in jsondecode(aws_ecs_task_definition.identity_probe[0].container_definitions) : c.name => c }["identity-probe"].dependsOn == [{ containerName = "throwaway-account", condition = "SUCCESS" }]
    error_message = "The probe container starts only after the account container exited 0."
  }
  assert {
    condition = (
      aws_ecs_task_definition.identity_probe[0].pid_mode == null &&
      [for v in aws_ecs_task_definition.identity_probe[0].volume : v.name] == ["stage-e-handoff"] &&
      { for c in jsondecode(aws_ecs_task_definition.identity_probe[0].container_definitions) : c.name => c }["throwaway-account"].mountPoints == [{ sourceVolume = "stage-e-handoff", containerPath = "/stage-e", readOnly = false }] &&
      { for c in jsondecode(aws_ecs_task_definition.identity_probe[0].container_definitions) : c.name => c }["identity-probe"].mountPoints == [{ sourceVolume = "stage-e-handoff", containerPath = "/stage-e", readOnly = true }] &&
      { for c in jsondecode(aws_ecs_task_definition.identity_probe[0].container_definitions) : c.name => c }["throwaway-account"].user == "0" &&
      !contains(keys({ for c in jsondecode(aws_ecs_task_definition.identity_probe[0].container_definitions) : c.name => c }["identity-probe"]), "user")
    )
    error_message = "The containers share only the ephemeral hand-off volume, never a PID namespace."
  }
  assert {
    condition = alltrue([
      for k in ["identity-bootstrap", "IDENTITY_OWNER", "rds!", "REDIS_PASSWORD", "PRIVATE KEY", "munaxa-nonprod/identity:", "DATABASE"] :
      !strcontains(jsonencode([{ for c in jsondecode(aws_ecs_task_definition.identity_probe[0].container_definitions) : c.name => c }["identity-probe"].secrets, { for c in jsondecode(aws_ecs_task_definition.identity_probe[0].container_definitions) : c.name => c }["identity-probe"].environment]), k)
      ]) && alltrue([
      for k in ["identity-bootstrap", "IDENTITY_OWNER", "rds!", "REDIS_PASSWORD", "PRIVATE KEY", "munaxa-nonprod/identity:"] :
      !strcontains(jsonencode([{ for c in jsondecode(aws_ecs_task_definition.identity_probe[0].container_definitions) : c.name => c }["throwaway-account"].secrets, { for c in jsondecode(aws_ecs_task_definition.identity_probe[0].container_definitions) : c.name => c }["throwaway-account"].environment]), k)
    ])
    error_message = "Neither container names the operator credential, the RDS master secret, the service bundle or a key; the probe container names no database variable."
  }
  assert {
    condition = (
      { for e in { for c in jsondecode(aws_ecs_task_definition.identity_probe[0].container_definitions) : c.name => c }["identity-probe"].environment : e.name => e.value }["PROBE_ACCOUNT"] == "throwaway" &&
      { for e in { for c in jsondecode(aws_ecs_task_definition.identity_probe[0].container_definitions) : c.name => c }["identity-probe"].environment : e.name => e.value }["PROBE_ORGANISATION"] == "munaxa-stage-e-checks" &&
      { for e in { for c in jsondecode(aws_ecs_task_definition.identity_probe[0].container_definitions) : c.name => c }["identity-probe"].environment : e.name => e.value }["PROBE_STAGE"] == "probe" &&
      { for e in { for c in jsondecode(aws_ecs_task_definition.identity_probe[0].container_definitions) : c.name => c }["throwaway-account"].environment : e.name => e.value } == { NODE_ENV = "production", PROBE_STAGE = "account", PROBE_ACCOUNT = "throwaway", PROBE_HANDOFF_DIR = "/stage-e" }
    )
    error_message = "Throwaway mode pins its own organisation, never munaxa-group, and each container its stage."
  }
  assert {
    condition = (
      aws_ecs_task_definition.identity_probe[0].execution_role_arn == aws_iam_role.identity_bootstrap_execution[0].arn &&
      (aws_ecs_task_definition.identity_probe[0].task_role_arn == null || aws_ecs_task_definition.identity_probe[0].task_role_arn == "") &&
      { for c in jsondecode(aws_ecs_task_definition.identity_probe[0].container_definitions) : c.name => c }["throwaway-account"].command == { for c in jsondecode(aws_ecs_task_definition.identity_probe[0].container_definitions) : c.name => c }["identity-probe"].command &&
      { for c in jsondecode(aws_ecs_task_definition.identity_probe[0].container_definitions) : c.name => c }["throwaway-account"].readonlyRootFilesystem == true && { for c in jsondecode(aws_ecs_task_definition.identity_probe[0].container_definitions) : c.name => c }["throwaway-account"].linuxParameters.capabilities.drop == ["ALL"] &&
      strcontains({ for c in jsondecode(aws_ecs_task_definition.identity_probe[0].container_definitions) : c.name => c }["throwaway-account"].command[3], "scripts/bootstrap-account.mjs") &&
      strcontains({ for c in jsondecode(aws_ecs_task_definition.identity_probe[0].container_definitions) : c.name => c }["throwaway-account"].command[3], "munaxa-stage-e-checks")
    )
    error_message = "Throwaway mode keeps the bootstrap execution role, no task role, read-only and capability-free containers, and the same pinned loader in both."
  }
}

run "identity_probe_account_is_throwaway_or_operator" {
  command = plan

  variables {
    identity_probe_account = "admin"
  }

  expect_failures = [var.identity_probe_account]
}

run "identity_probe_pin_must_be_a_full_commit_and_sha256" {
  command = plan

  variables {
    identity_probe_source = {
      commit = "0123456"
      sha256 = ""
    }
  }

  expect_failures = [var.identity_probe_source]
}

# --- AW-01: the hardened Identity contract (report 2026-11-11-identity-aw01-remediation) ---------
#
# Identity main after identity#7 to #14 refuses NODE_ENV=production without MFA_ENCRYPTION_KEYS,
# a MFA_ENCRYPTION_PRIMARY_KID that names one of its entries, and IDENTITY_PASSWORD_RESET=disabled.
# identity_security_config switches that contract on with the image; null keeps release 5277d71's
# task definition exactly as Config A1 registered it.

run "aw01_without_security_config_identity_keeps_the_5277d71_contract" {
  command = plan

  override_resource {
    target          = aws_secretsmanager_secret.service["identity"]
    override_during = plan
    values          = { arn = "arn:aws:secretsmanager:eu-central-1:229251310592:secret:munaxa-nonprod/identity-AbCdEf" }
  }

  variables {
    db_bootstrap_products = ["identity"]
    secret_version_ids    = { identity = "00000000-0000-4000-8000-000000000001" }
    images = {
      identity_api     = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-identity/api@sha256:aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"
      identity_migrate = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-identity/migrate@sha256:bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb"
    }
  }

  assert {
    condition = sort([for e in jsondecode(module.identity[0].task_definition_container_definitions)[0].environment : e.name]) == sort([
      "CSRF_TRUSTED_ORIGINS", "IDENTITY_AUTH_AUDIENCE", "IDENTITY_BASE_URL", "IDENTITY_DEFAULT_ORGANISATION", "IDENTITY_SIGNING_ALGORITHM",
      "IDENTITY_SIGNING_KID", "LOG_PRETTY", "NODE_ENV", "PORT", "TRUST_PROXY_HOPS",
    ])
    error_message = "Without identity_security_config the Identity environment is exactly the ten names release 5277d71 reads."
  }
  assert {
    condition = jsonencode(jsondecode(module.identity[0].task_definition_container_definitions)[0].environment) == jsonencode([
      { name = "CSRF_TRUSTED_ORIGINS", value = "https://id.test.munaxa.com,https://work.test.munaxa.com,https://operator.test.munaxa.com" },
      { name = "IDENTITY_AUTH_AUDIENCE", value = "munaxa-work,munaxa-control" },
      { name = "IDENTITY_BASE_URL", value = "https://id.test.munaxa.com" },
      { name = "IDENTITY_DEFAULT_ORGANISATION", value = "" },
      { name = "IDENTITY_SIGNING_ALGORITHM", value = "ES256" },
      { name = "IDENTITY_SIGNING_KID", value = "identity-test-2026-11" },
      { name = "LOG_PRETTY", value = "false" },
      { name = "NODE_ENV", value = "production" },
      { name = "PORT", value = "4001" },
      { name = "TRUST_PROXY_HOPS", value = "1" },
    ])
    error_message = "Without identity_security_config every Identity environment value is the one release 5277d71 runs with."
  }
  assert {
    condition     = jsondecode(module.identity[0].task_definition_container_definitions)[0].image == var.images.identity_api && length(jsondecode(module.identity[0].task_definition_container_definitions)) == 2 && jsondecode(module.identity[0].task_definition_container_definitions)[1].name == "valkey"
    error_message = "Without identity_security_config Identity keeps its digest and its single Valkey sidecar."
  }
  assert {
    condition = [for s in jsondecode(module.identity[0].task_definition_container_definitions)[0].secrets : s.valueFrom] == [
      for k in ["DATABASE_URL", "IDENTITY_SIGNING_PRIVATE_KEY", "IDENTITY_SIGNING_SECRET", "REDIS_URL", "REDIS_PASSWORD"] :
      "arn:aws:secretsmanager:eu-central-1:229251310592:secret:munaxa-nonprod/identity-AbCdEf:${k}::00000000-0000-4000-8000-000000000001"
    ]
    error_message = "Without identity_security_config Identity reads exactly its five bundle keys, pinned, and no MFA_ENCRYPTION_KEYS (5277d71 does not read it and a missing JSON key stops the task)."
  }
  assert {
    condition     = !strcontains(module.identity[0].task_definition_container_definitions, "MFA_") && !strcontains(module.identity[0].task_definition_container_definitions, "IDENTITY_PASSWORD_RESET")
    error_message = "Release 5277d71's task definition carries no MFA or password-reset setting."
  }
}

run "aw01_hardened_identity_reads_the_mfa_key_ring_and_disables_reset" {
  command = plan

  override_resource {
    target          = aws_secretsmanager_secret.service["identity"]
    override_during = plan
    values          = { arn = "arn:aws:secretsmanager:eu-central-1:229251310592:secret:munaxa-nonprod/identity-AbCdEf" }
  }
  override_resource {
    target          = aws_secretsmanager_secret.service["identity-migrate"]
    override_during = plan
    values          = { arn = "arn:aws:secretsmanager:eu-central-1:229251310592:secret:munaxa-nonprod/identity-migrate-GhIjKl" }
  }

  variables {
    db_bootstrap_products = ["identity"]
    secret_version_ids    = { identity = "00000000-0000-4000-8000-000000000002" }
    images = {
      identity_api     = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-identity/api@sha256:cccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccc"
      identity_migrate = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-identity/migrate@sha256:dddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddd"
    }
    identity_security_config = {
      mfa_primary_kid = "nonprod-2026-11"
      mfa_policy      = "off"
    }
  }

  # 1, 2: the bundle contract has the key, and the task reads it from the identity bundle, pinned.
  assert {
    condition     = local.secret_keys["identity"] == ["DATABASE_URL", "IDENTITY_SIGNING_PRIVATE_KEY", "IDENTITY_SIGNING_SECRET", "REDIS_URL", "REDIS_PASSWORD", "MFA_ENCRYPTION_KEYS"]
    error_message = "The identity bundle contract gains MFA_ENCRYPTION_KEYS and nothing else."
  }
  assert {
    condition = {
      for s in jsondecode(module.identity[0].task_definition_container_definitions)[0].secrets : s.name => s.valueFrom
    }["MFA_ENCRYPTION_KEYS"] == "arn:aws:secretsmanager:eu-central-1:229251310592:secret:munaxa-nonprod/identity-AbCdEf:MFA_ENCRYPTION_KEYS::00000000-0000-4000-8000-000000000002"
    error_message = "MFA_ENCRYPTION_KEYS comes from its own JSON key of the identity bundle, at the pinned version: never another key, bundle or version."
  }
  assert {
    condition     = length(jsondecode(module.identity[0].task_definition_container_definitions)[0].secrets) == 6 && alltrue([for s in jsondecode(module.identity[0].task_definition_container_definitions)[0].secrets : s.valueFrom == "arn:aws:secretsmanager:eu-central-1:229251310592:secret:munaxa-nonprod/identity-AbCdEf:${s.name}::00000000-0000-4000-8000-000000000002"])
    error_message = "Every Identity secret is the JSON key of its own name in the identity bundle; no alias maps MFA_ENCRYPTION_KEYS to the signing key or the pepper."
  }

  # 3, 4, 5: the plain settings.
  assert {
    condition = {
      for e in jsondecode(module.identity[0].task_definition_container_definitions)[0].environment : e.name => e.value
      if contains(["MFA_ENCRYPTION_PRIMARY_KID", "MFA_POLICY", "MFA_PRIVILEGED_ROLES", "IDENTITY_PASSWORD_RESET"], e.name)
      } == {
      MFA_ENCRYPTION_PRIMARY_KID = "nonprod-2026-11"
      MFA_POLICY                 = "off"
      IDENTITY_PASSWORD_RESET    = "disabled"
    }
    error_message = "The hardened image gets its primary kid, an explicit MFA_POLICY=off, password reset disabled, and no MFA_PRIVILEGED_ROLES with policy off."
  }
  assert {
    condition     = length(jsondecode(module.identity[0].task_definition_container_definitions)[0].environment) == 14
    error_message = "The hardened environment is the ten 5277d71 names plus exactly four."
  }
  # The organisation role API is stated, off, because the hardened image refuses to start in
  # production with it on and no product credential (Work security review M-4).
  assert {
    condition = {
      for e in jsondecode(module.identity[0].task_definition_container_definitions)[0].environment : e.name => e.value
    }["IDENTITY_ORGANISATION_API"] == "disabled"
    error_message = "The hardened image gets IDENTITY_ORGANISATION_API=disabled by default."
  }

  # 6: no secret in the plain environment, and no name is both.
  assert {
    condition = length(setintersection(
      [for e in jsondecode(module.identity[0].task_definition_container_definitions)[0].environment : e.name],
      [for s in jsondecode(module.identity[0].task_definition_container_definitions)[0].secrets : s.name],
    )) == 0
    error_message = "No variable is both a plain value and a secret (a plain MFA_ENCRYPTION_KEYS would override nothing and leak everything)."
  }
  assert {
    condition = !anytrue([
      for e in jsondecode(module.identity[0].task_definition_container_definitions)[0].environment :
      can(regex("[A-Za-z0-9_-]+=[A-Za-z0-9+/_-]{43}", e.value)) || strcontains(e.value, "PRIVATE KEY")
    ])
    error_message = "No plain value has the shape of an MFA key entry or a private key."
  }

  # 7: other bundles are unchanged.
  assert {
    condition = (
      local.secret_keys["control-api"] == ["DATABASE_URL"] &&
      local.secret_keys["work-api"] == ["DATABASE_URL", "PII_MATCH_SECRET", "CONTROL_PLANE_TOKEN"] &&
      local.secret_keys["school-api"] == ["DATABASE_URL", "JWT_ACCESS_SECRET", "JWT_REFRESH_SECRET", "CONTROL_PLANE_TOKEN", "RESEND_API_KEY"] &&
      alltrue([for k in ["identity-migrate", "control-migrate", "work-migrate", "school-migrate"] : local.secret_keys[k] == ["DATABASE_MIGRATION_URL"]]) &&
      length(aws_secretsmanager_secret.service) == 8
    )
    error_message = "Only the identity bundle contract changes; no bundle is added or removed."
  }
  assert {
    condition = (
      !strcontains(aws_ecs_task_definition.identity_bootstrap[0].container_definitions, "MFA_") &&
      !strcontains(module.migrate["identity"].task_definition_container_definitions, "MFA_")
    )
    error_message = "The migration and bootstrap tasks do not read the MFA key ring: only the API seals and opens TOTP secrets."
  }

  # 9: the execution/task role split holds: Identity still has no task role.
  assert {
    condition     = module.identity[0].task_role_arn == null
    error_message = "Identity runs without a task role; only its execution role reads the bundle."
  }

  # 10: still the pinned digest.
  assert {
    condition     = jsondecode(module.identity[0].task_definition_container_definitions)[0].image == var.images.identity_api && can(regex("@sha256:[0-9a-f]{64}$", jsondecode(module.identity[0].task_definition_container_definitions)[0].image))
    error_message = "The Identity task definition runs the digest-pinned identity_api image."
  }
}

run "aw01_privileged_policy_passes_its_role_keys" {
  command = plan

  variables {
    environment = "prod"
    vpc_cidr    = "10.131.0.0/16"
    # Production Identity: the shared cache, never the sidecar (variables.tf).
    valkey_image       = ""
    identity_cache     = { node_type = "cache.t4g.micro", replicas = 0, engine_version = "8.1", auth_token_version = 1 }
    secret_version_ids = { identity = "00000000-0000-4000-8000-000000000001" }
    images = {
      identity_api = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-identity/api@sha256:cccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccc"
    }
    identity_security_config = {
      mfa_primary_kid      = "prod-2026-12"
      mfa_policy           = "privileged"
      mfa_privileged_roles = ["role-a", "role-b"]
    }
  }

  assert {
    condition     = tomap(local.identity_security_environment) == tomap({ MFA_ENCRYPTION_PRIMARY_KID = "prod-2026-12", MFA_POLICY = "privileged", MFA_PRIVILEGED_ROLES = "role-a,role-b", IDENTITY_PASSWORD_RESET = "disabled" })
    error_message = "With privileged, MFA_PRIVILEGED_ROLES is the comma-joined role keys Identity's list() parses back."
  }
}

run "aw01_privileged_without_roles_is_refused" {
  command = plan
  variables {
    identity_security_config = { mfa_primary_kid = "nonprod-2026-11", mfa_policy = "privileged" }
  }
  expect_failures = [var.identity_security_config]
}

run "aw01_roles_without_privileged_are_refused" {
  command = plan
  variables {
    identity_security_config = { mfa_primary_kid = "nonprod-2026-11", mfa_policy = "off", mfa_privileged_roles = ["role-a"] }
  }
  expect_failures = [var.identity_security_config]
}

run "aw01_an_unknown_policy_is_refused" {
  command = plan
  variables {
    identity_security_config = { mfa_primary_kid = "nonprod-2026-11", mfa_policy = "required" }
  }
  expect_failures = [var.identity_security_config]
}

run "aw01_a_kid_with_a_key_entry_is_refused" {
  command = plan
  variables {
    identity_security_config = { mfa_primary_kid = "k1=not-a-real-key", mfa_policy = "off" }
  }
  expect_failures = [var.identity_security_config]
}

run "aw01_a_key_shaped_kid_is_refused" {
  command = plan
  variables {
    # 43 characters, the length of 32 bytes in base64url. Not key material: a fixed test string.
    identity_security_config = { mfa_primary_kid = "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA", mfa_policy = "off" }
  }
  expect_failures = [var.identity_security_config]
}

run "aw01_a_role_key_with_a_comma_is_refused" {
  command = plan
  variables {
    identity_security_config = { mfa_primary_kid = "nonprod-2026-11", mfa_policy = "privileged", mfa_privileged_roles = ["role-a,role-b"] }
  }
  expect_failures = [var.identity_security_config]
}

# --- Company sign-in (identity_sso_config; munaxa-identity#32, ADR-0007) -------------------------
#
# Null leaves the hardened contract above unchanged. Set, Identity gets IDENTITY_SSO=enabled and the
# public client id of each configured provider, and reads exactly that provider's client secret from
# its bundle, pinned. A provider not configured adds neither a variable nor a bundle key.

run "sso_microsoft_only_adds_its_id_and_its_secret_and_nothing_for_google" {
  command = plan

  override_resource {
    target          = aws_secretsmanager_secret.service["identity"]
    override_during = plan
    values          = { arn = "arn:aws:secretsmanager:eu-central-1:229251310592:secret:munaxa-nonprod/identity-AbCdEf" }
  }
  override_resource {
    target          = aws_secretsmanager_secret.service["identity-migrate"]
    override_during = plan
    values          = { arn = "arn:aws:secretsmanager:eu-central-1:229251310592:secret:munaxa-nonprod/identity-migrate-GhIjKl" }
  }

  variables {
    db_bootstrap_products = ["identity"]
    secret_version_ids    = { identity = "00000000-0000-4000-8000-000000000003" }
    images = {
      identity_api     = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-identity/api@sha256:cccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccc"
      identity_migrate = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-identity/migrate@sha256:dddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddd"
    }
    identity_security_config = { mfa_primary_kid = "nonprod-2026-11", mfa_policy = "off" }
    identity_sso_config      = { microsoft_client_id = "0a1b2c3d-1111-4222-8333-444455556666" }
  }

  assert {
    condition     = local.secret_keys["identity"] == ["DATABASE_URL", "IDENTITY_SIGNING_PRIVATE_KEY", "IDENTITY_SIGNING_SECRET", "REDIS_URL", "REDIS_PASSWORD", "MFA_ENCRYPTION_KEYS", "IDENTITY_SSO_MICROSOFT_CLIENT_SECRET"]
    error_message = "The identity bundle contract gains the Microsoft client secret and nothing for Google."
  }
  assert {
    condition = {
      for s in jsondecode(module.identity[0].task_definition_container_definitions)[0].secrets : s.name => s.valueFrom
    }["IDENTITY_SSO_MICROSOFT_CLIENT_SECRET"] == "arn:aws:secretsmanager:eu-central-1:229251310592:secret:munaxa-nonprod/identity-AbCdEf:IDENTITY_SSO_MICROSOFT_CLIENT_SECRET::00000000-0000-4000-8000-000000000003"
    error_message = "Identity reads the Microsoft client secret from its own bundle, pinned to the version."
  }
  assert {
    condition = {
      for e in jsondecode(module.identity[0].task_definition_container_definitions)[0].environment : e.name => e.value
      if startswith(e.name, "IDENTITY_SSO")
      } == {
      IDENTITY_SSO                     = "enabled"
      IDENTITY_SSO_MICROSOFT_CLIENT_ID = "0a1b2c3d-1111-4222-8333-444455556666"
    }
    error_message = "The plain environment gains IDENTITY_SSO=enabled and the Microsoft client id only."
  }
  assert {
    condition     = !strcontains(module.identity[0].task_definition_container_definitions, "GOOGLE")
    error_message = "A provider that is not configured adds nothing to the task definition."
  }
}

run "sso_both_providers" {
  command = plan

  override_resource {
    target          = aws_secretsmanager_secret.service["identity"]
    override_during = plan
    values          = { arn = "arn:aws:secretsmanager:eu-central-1:229251310592:secret:munaxa-nonprod/identity-AbCdEf" }
  }

  variables {
    db_bootstrap_products = ["identity"]
    images = {
      identity_api = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-identity/api@sha256:cccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccc"
    }
    identity_security_config = { mfa_primary_kid = "nonprod-2026-11", mfa_policy = "off" }
    identity_sso_config = {
      microsoft_client_id = "0a1b2c3d-1111-4222-8333-444455556666"
      google_client_id    = "123456789012-abcdefghijklmnopqrstuv.apps.googleusercontent.com"
    }
  }

  assert {
    condition     = slice(local.secret_keys["identity"], 6, 8) == ["IDENTITY_SSO_MICROSOFT_CLIENT_SECRET", "IDENTITY_SSO_GOOGLE_CLIENT_SECRET"]
    error_message = "Both client secrets join the identity bundle contract."
  }
  assert {
    condition = {
      for e in jsondecode(module.identity[0].task_definition_container_definitions)[0].environment : e.name => e.value
    }["IDENTITY_SSO_GOOGLE_CLIENT_ID"] == "123456789012-abcdefghijklmnopqrstuv.apps.googleusercontent.com"
    error_message = "The Google client id is a plain variable."
  }
}

run "sso_needs_the_hardened_identity_contract" {
  command = plan
  variables {
    identity_sso_config = { microsoft_client_id = "0a1b2c3d-1111-4222-8333-444455556666" }
  }
  expect_failures = [var.identity_sso_config]
}

run "sso_refuses_no_provider" {
  command = plan
  variables {
    identity_security_config = { mfa_primary_kid = "nonprod-2026-11", mfa_policy = "off" }
    identity_sso_config      = {}
  }
  expect_failures = [var.identity_sso_config]
}

run "sso_refuses_a_microsoft_id_that_is_not_a_guid" {
  command = plan
  variables {
    identity_security_config = { mfa_primary_kid = "nonprod-2026-11", mfa_policy = "off" }
    identity_sso_config      = { microsoft_client_id = "contoso.onmicrosoft.com" }
  }
  expect_failures = [var.identity_sso_config]
}

run "sso_refuses_a_google_id_of_the_wrong_shape" {
  command = plan
  variables {
    identity_security_config = { mfa_primary_kid = "nonprod-2026-11", mfa_policy = "off" }
    identity_sso_config      = { google_client_id = "GOCSPX-looks-like-a-secret" }
  }
  expect_failures = [var.identity_sso_config]
}

# --- Identity as an OIDC provider (identity_oidc_clients; munaxa-identity#33, ADR-0008) -----------
#
# Empty leaves everything above unchanged. Set, Identity gets IDENTITY_OIDC_PROVIDER=enabled and the
# public client list in its own `id|organisation|uri uri;...` form, reads IDENTITY_OIDC_CLIENT_SECRETS
# from its own secret <env>/identity-oidc-clients (never the identity bundle), pinned, and the Docs
# API may call the Identity host.

run "oidc_provider_off_by_default_adds_nothing" {
  command = plan

  assert {
    condition     = !contains(local.identity_secret_keys, "IDENTITY_OIDC_CLIENT_SECRETS") && length(local.identity_oidc_environment) == 0
    error_message = "With no clients the identity contract and environment are unchanged."
  }
  assert {
    condition     = !contains(split(",", local.docs_outbound_http_allowlist), var.hosts.identity)
    error_message = "With no clients Docs may not call the Identity host."
  }
}

run "oidc_provider_with_clients" {
  command = plan

  override_resource {
    target          = aws_secretsmanager_secret.service["identity"]
    override_during = plan
    values          = { arn = "arn:aws:secretsmanager:eu-central-1:229251310592:secret:munaxa-nonprod/identity-AbCdEf" }
  }

  override_data {
    target = data.aws_secretsmanager_secret.identity_oidc_clients[0]
    values = { arn = "arn:aws:secretsmanager:eu-central-1:229251310592:secret:munaxa-nonprod/identity-oidc-clients-GhIjKl" }
  }

  variables {
    db_bootstrap_products = ["identity"]
    secret_version_ids    = { identity = "00000000-0000-4000-8000-000000000003", identity-oidc-clients = "00000000-0000-4000-8000-000000000004" }
    images = {
      identity_api = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-identity/api@sha256:cccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccc"
    }
    identity_security_config = { mfa_primary_kid = "nonprod-2026-11", mfa_policy = "off" }
    identity_oidc_clients = [
      { client_id = "docs-munaxa-group", organisation = "munaxa-group", redirect_uris = ["https://docs.test.munaxa.com/auth/federation/callback"] },
      { client_id = "school-acme", organisation = "acme", redirect_uris = ["https://school.test.munaxa.com/a", "https://school.test.munaxa.com/b"] },
    ]
  }

  assert {
    condition     = !contains(local.secret_keys["identity"], "IDENTITY_OIDC_CLIENT_SECRETS")
    error_message = "The client secrets never join the identity bundle; they have their own secret."
  }
  assert {
    condition = {
      for s in jsondecode(module.identity[0].task_definition_container_definitions)[0].secrets : s.name => s.valueFrom
    }["IDENTITY_OIDC_CLIENT_SECRETS"] == "arn:aws:secretsmanager:eu-central-1:229251310592:secret:munaxa-nonprod/identity-oidc-clients-GhIjKl:IDENTITY_OIDC_CLIENT_SECRETS::00000000-0000-4000-8000-000000000004"
    error_message = "Identity reads the client secrets from their own secret, pinned to its version."
  }
  assert {
    condition     = length([for s in jsondecode(module.identity[0].task_definition_container_definitions)[0].secrets : s if startswith(s.valueFrom, "arn:aws:secretsmanager:eu-central-1:229251310592:secret:munaxa-nonprod/identity-AbCdEf:")]) == length(local.secret_keys["identity"])
    error_message = "Every other Identity secret still comes from the identity bundle."
  }
  assert {
    condition = module.identity[0].execution_role_secret_arns == tolist([
      "arn:aws:secretsmanager:eu-central-1:229251310592:secret:munaxa-nonprod/identity-AbCdEf",
      "arn:aws:secretsmanager:eu-central-1:229251310592:secret:munaxa-nonprod/identity-oidc-clients-GhIjKl",
    ])
    error_message = "Identity's execution role reads its bundle and exactly the operator-created client-secret secret."
  }
  assert {
    condition = {
      for e in jsondecode(module.identity[0].task_definition_container_definitions)[0].environment : e.name => e.value
      if startswith(e.name, "IDENTITY_OIDC")
      } == {
      IDENTITY_OIDC_PROVIDER = "enabled"
      IDENTITY_OIDC_CLIENTS  = "docs-munaxa-group|munaxa-group|https://docs.test.munaxa.com/auth/federation/callback;school-acme|acme|https://school.test.munaxa.com/a https://school.test.munaxa.com/b"
    }
    error_message = "The plain environment gains the switch and the client list in Identity's format."
  }
  assert {
    condition     = contains(split(",", local.docs_outbound_http_allowlist), var.hosts.identity)
    error_message = "Docs may call the Identity host for discovery, keys and the token endpoint."
  }
}

run "oidc_provider_needs_the_hardened_identity_contract" {
  command = plan
  variables {
    identity_oidc_clients = [{ client_id = "docs-acme", organisation = "acme", redirect_uris = ["https://docs.test.munaxa.com/auth/federation/callback"] }]
  }
  expect_failures = [var.identity_oidc_clients]
}

run "oidc_provider_refuses_http_redirect" {
  command = plan
  variables {
    identity_security_config = { mfa_primary_kid = "nonprod-2026-11", mfa_policy = "off" }
    identity_oidc_clients    = [{ client_id = "docs-acme", organisation = "acme", redirect_uris = ["http://docs.test.munaxa.com/cb"] }]
  }
  expect_failures = [var.identity_oidc_clients]
}

run "oidc_provider_refuses_a_separator_in_a_redirect" {
  command = plan
  variables {
    identity_security_config = { mfa_primary_kid = "nonprod-2026-11", mfa_policy = "off" }
    identity_oidc_clients    = [{ client_id = "docs-acme", organisation = "acme", redirect_uris = ["https://docs.test.munaxa.com/cb;evil|x"] }]
  }
  expect_failures = [var.identity_oidc_clients]
}

run "oidc_provider_refuses_a_duplicate_or_malformed_client" {
  command = plan
  variables {
    identity_security_config = { mfa_primary_kid = "nonprod-2026-11", mfa_policy = "off" }
    identity_oidc_clients = [
      { client_id = "docs-acme", organisation = "acme", redirect_uris = ["https://docs.test.munaxa.com/cb"] },
      { client_id = "docs-acme", organisation = "acme", redirect_uris = ["https://docs.test.munaxa.com/cb"] },
    ]
  }
  expect_failures = [var.identity_oidc_clients]
}

# --- Invitations into a customer's own organisation (identity_oidc_invite_clients; identity#38-#40)

run "identity_oidc_invites_off_by_default" {
  command = plan
  variables {
    identity_security_config = { mfa_primary_kid = "nonprod-2026-11", mfa_policy = "off" }
    identity_oidc_clients    = [{ client_id = "school-acme", organisation = "acme", redirect_uris = ["https://school.test.munaxa.com/cb"] }]
  }
  assert {
    condition     = !contains(keys(local.identity_oidc_environment), "IDENTITY_OIDC_ACCOUNT_INVITES") && !contains(keys(local.identity_oidc_environment), "IDENTITY_OIDC_INVITE_CLIENTS")
    error_message = "Without identity_oidc_invite_clients, invitations stay off."
  }
}

run "identity_oidc_invites_on_for_a_customer_organisation" {
  command = plan
  variables {
    identity_security_config     = { mfa_primary_kid = "nonprod-2026-11", mfa_policy = "off" }
    identity_email_config        = { from_address = "no-reply@mail.munaxa.com" }
    identity_oidc_clients        = [{ client_id = "school-acme", organisation = "acme", redirect_uris = ["https://school.test.munaxa.com/cb"] }]
    identity_oidc_invite_clients = ["school-acme"]
  }
  assert {
    condition     = local.identity_oidc_environment["IDENTITY_OIDC_ACCOUNT_INVITES"] == "enabled" && local.identity_oidc_environment["IDENTITY_OIDC_INVITE_CLIENTS"] == "school-acme"
    error_message = "A named client may invite: the switch and the list reach Identity."
  }
}

# ADR-0010 (one account, many organisations): an inviting client may share its organisation with
# another product's client, as Identity itself allows.
run "identity_oidc_invites_allow_a_shared_organisation" {
  command = plan
  variables {
    identity_security_config = { mfa_primary_kid = "nonprod-2026-11", mfa_policy = "off" }
    identity_email_config    = { from_address = "no-reply@mail.munaxa.com" }
    identity_oidc_clients = [
      { client_id = "school-acme", organisation = "Acme", redirect_uris = ["https://school.test.munaxa.com/cb"] },
      { client_id = "docs-acme", organisation = "acme", redirect_uris = ["https://docs.test.munaxa.com/cb"] },
    ]
    identity_oidc_invite_clients = ["school-acme"]
  }
  assert {
    condition     = local.identity_oidc_environment["IDENTITY_OIDC_INVITE_CLIENTS"] == "school-acme"
    error_message = "A client sharing its organisation with another product may still invite."
  }
}

run "identity_oidc_invites_refuse_an_unknown_client" {
  command = plan
  variables {
    identity_security_config     = { mfa_primary_kid = "nonprod-2026-11", mfa_policy = "off" }
    identity_email_config        = { from_address = "no-reply@mail.munaxa.com" }
    identity_oidc_clients        = [{ client_id = "school-acme", organisation = "acme", redirect_uris = ["https://school.test.munaxa.com/cb"] }]
    identity_oidc_invite_clients = ["school-other"]
  }
  expect_failures = [var.identity_oidc_invite_clients]
}

run "identity_oidc_invites_need_email" {
  command = plan
  variables {
    identity_security_config     = { mfa_primary_kid = "nonprod-2026-11", mfa_policy = "off" }
    identity_oidc_clients        = [{ client_id = "school-acme", organisation = "acme", redirect_uris = ["https://school.test.munaxa.com/cb"] }]
    identity_oidc_invite_clients = ["school-acme"]
  }
  expect_failures = [var.identity_oidc_invite_clients]
}

# --- School signs in through Identity (school_identity_sign_in; munaxa-school#32) ----------------

run "school_identity_sign_in_off_by_default" {
  command = plan

  assert {
    condition     = jsonencode(local.school_identity_environment) == jsonencode({ STAFF_PASSWORD_SIGN_IN = "enabled" }) && !contains(local.secret_keys["school-api"], "IDENTITY_SIGN_IN_CLIENT_SECRETS")
    error_message = "With no schools staff passwords stay on and the bundle contract is unchanged."
  }
}

run "school_identity_sign_in_paired_with_identity" {
  command = plan

  variables {
    identity_security_config = { mfa_primary_kid = "nonprod-2026-11", mfa_policy = "off" }
    identity_oidc_clients = [
      { client_id = "school-al-noor", organisation = "al-noor", redirect_uris = ["https://school.test.munaxa.com/api/v1/auth/identity/callback"] },
    ]
    school_identity_sign_in = [{ school = "al-noor", client_id = "school-al-noor", organisation = "al-noor" }]
  }

  assert {
    condition = jsonencode(local.school_identity_environment) == jsonencode({
      STAFF_PASSWORD_SIGN_IN        = "disabled"
      IDENTITY_SIGN_IN              = "enabled"
      IDENTITY_ISSUER               = "https://${var.hosts.identity}"
      IDENTITY_SIGN_IN_REDIRECT_URI = "https://school.test.munaxa.com/api/v1/auth/identity/callback"
      IDENTITY_SIGN_IN_CLIENTS      = "al-noor|school-al-noor|al-noor"
      IDENTITY_PUBLIC_KEYS          = var.identity_public_keys
    })
    error_message = "School gets Munaxa-only staff sign-in, the switch, Identity's issuer, its callback, the pairing and Identity's public keys."
  }
  assert {
    condition     = local.docs_password_sign_in == "enabled"
    error_message = "A School client does not make Docs Munaxa-only."
  }
  assert {
    condition     = contains(local.secret_keys["school-api"], "IDENTITY_SIGN_IN_CLIENT_SECRETS")
    error_message = "The client secrets join the school-api bundle contract."
  }
}

run "school_app_sign_in_returns_to_the_staff_apps" {
  command = plan

  variables {
    identity_security_config = { mfa_primary_kid = "nonprod-2026-11", mfa_policy = "off" }
    identity_oidc_clients = [
      { client_id = "school-al-noor", organisation = "al-noor", redirect_uris = ["https://school.test.munaxa.com/api/v1/auth/identity/callback"] },
    ]
    school_identity_sign_in = [{ school = "al-noor", client_id = "school-al-noor", organisation = "al-noor" }]
    school_app_sign_in      = { returns = ["com.munaxa.teacher://signed-in", "com.munaxa.driver://signed-in"], test_schemes = true }
  }

  assert {
    condition     = local.school_identity_environment["IDENTITY_APP_REDIRECT_URI"] == "com.munaxa.teacher://signed-in,com.munaxa.driver://signed-in"
    error_message = "School lists every staff app's return address, in order (the first is the default)."
  }
  assert {
    condition     = local.school_identity_environment["IDENTITY_APP_TEST_SCHEMES"] == "allowed"
    error_message = "Test schemes are switched on only when asked for."
  }
}

run "school_app_sign_in_https_only_without_test_schemes" {
  command = plan

  variables {
    identity_security_config = { mfa_primary_kid = "nonprod-2026-11", mfa_policy = "off" }
    identity_oidc_clients = [
      { client_id = "school-al-noor", organisation = "al-noor", redirect_uris = ["https://school.test.munaxa.com/api/v1/auth/identity/callback"] },
    ]
    school_identity_sign_in = [{ school = "al-noor", client_id = "school-al-noor", organisation = "al-noor" }]
    school_app_sign_in      = { returns = ["com.munaxa.driver://signed-in"] }
  }
  expect_failures = [var.school_app_sign_in]
}

run "school_app_sign_in_test_schemes_refused_in_prod" {
  command = plan

  variables {
    environment              = "prod"
    valkey_image             = "" # production never has the sidecar (variables.tf)
    identity_security_config = { mfa_primary_kid = "nonprod-2026-11", mfa_policy = "off" }
    identity_oidc_clients = [
      { client_id = "school-al-noor", organisation = "al-noor", redirect_uris = ["https://school.test.munaxa.com/api/v1/auth/identity/callback"] },
    ]
    school_identity_sign_in = [{ school = "al-noor", client_id = "school-al-noor", organisation = "al-noor" }]
    school_app_sign_in      = { returns = ["com.munaxa.driver://signed-in"], test_schemes = true }
  }
  expect_failures = [var.school_app_sign_in]
}

run "school_app_sign_in_off_adds_nothing" {
  command = plan

  variables {
    identity_security_config = { mfa_primary_kid = "nonprod-2026-11", mfa_policy = "off" }
    identity_oidc_clients = [
      { client_id = "school-al-noor", organisation = "al-noor", redirect_uris = ["https://school.test.munaxa.com/api/v1/auth/identity/callback"] },
    ]
    school_identity_sign_in = [{ school = "al-noor", client_id = "school-al-noor", organisation = "al-noor" }]
  }

  assert {
    condition     = !contains(keys(local.school_identity_environment), "IDENTITY_APP_REDIRECT_URI") && !contains(keys(local.school_identity_environment), "IDENTITY_APP_TEST_SCHEMES")
    error_message = "Without school_app_sign_in the apps stay off."
  }
}

run "school_identity_sign_in_needs_the_identity_client" {
  command = plan
  variables {
    school_identity_sign_in = [{ school = "al-noor", client_id = "school-al-noor", organisation = "al-noor" }]
  }
  expect_failures = [var.school_identity_sign_in]
}

run "school_identity_sign_in_refuses_an_organisation_mismatch" {
  command = plan
  variables {
    identity_security_config = { mfa_primary_kid = "nonprod-2026-11", mfa_policy = "off" }
    identity_oidc_clients = [
      { client_id = "school-al-noor", organisation = "other", redirect_uris = ["https://school.test.munaxa.com/api/v1/auth/identity/callback"] },
    ]
    school_identity_sign_in = [{ school = "al-noor", client_id = "school-al-noor", organisation = "al-noor" }]
  }
  expect_failures = [var.school_identity_sign_in]
}

# --- School's first school and administrator (school_provision; munaxa-school#34) ---------------
#
# Null defines nothing. Set with the School API pinned, one run-only task from the School API image
# that reads only the school-api DATABASE_URL (pinned) and ADMIN_EMAIL from the one-run secret
# school-provision/<slug>; the slug and name are plain environment.

run "school_provision_off_by_default" {
  command = plan

  variables {
    images = {
      school_api = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-school/api@sha256:0000000000000000000000000000000000000000000000000000000000000000"
    }
  }

  assert {
    condition     = length(aws_ecs_task_definition.school_provision) == 0 && length(aws_iam_role.school_provision_execution) == 0
    error_message = "Without school_provision no provisioning task or role exists."
  }
}

run "school_provision_task" {
  command = plan

  override_resource {
    target          = aws_secretsmanager_secret.service["school-api"]
    override_during = plan
    values          = { arn = "arn:aws:secretsmanager:eu-central-1:229251310592:secret:munaxa-nonprod/school-api-AbCdEf" }
  }
  override_resource {
    target          = aws_kms_key.data
    override_during = plan
    values          = { arn = "arn:aws:kms:eu-central-1:229251310592:key/00000000-0000-4000-8000-00000000000d" }
  }
  override_resource {
    target          = aws_cloudwatch_log_group.ops
    override_during = plan
    values          = { arn = "arn:aws:logs:eu-central-1:229251310592:log-group:/munaxa/nonprod/ops" }
  }

  variables {
    secret_version_ids = { school-api = "00000000-0000-4000-8000-000000000005" }
    school_provision   = { slug = "munaxa-demo", name = "Munaxa Demo School" }
    images = {
      school_api = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-school/api@sha256:0000000000000000000000000000000000000000000000000000000000000000"
    }
  }

  assert {
    condition     = aws_ecs_task_definition.school_provision[0].family == "munaxa-nonprod-school-provision"
    error_message = "One run-only school-provision task is registered."
  }
  assert {
    condition = jsondecode(aws_ecs_task_definition.school_provision[0].container_definitions)[0].command == ["node", "dist/ops/provision-school.js"] && {
      for e in jsondecode(aws_ecs_task_definition.school_provision[0].container_definitions)[0].environment : e.name => e.value
      } == {
      NODE_ENV    = "production"
      SCHOOL_SLUG = "munaxa-demo"
      SCHOOL_NAME = "Munaxa Demo School"
      APPLY       = "yes"
    }
    error_message = "It runs School's provisioning script with the slug and name as plain environment."
  }
  assert {
    condition = {
      for s in jsondecode(aws_ecs_task_definition.school_provision[0].container_definitions)[0].secrets : s.name => s.valueFrom
      } == {
      DATABASE_URL = "arn:aws:secretsmanager:eu-central-1:229251310592:secret:munaxa-nonprod/school-api-AbCdEf:DATABASE_URL::00000000-0000-4000-8000-000000000005"
      ADMIN_EMAIL  = "arn:aws:secretsmanager:eu-central-1:229251310592:secret:munaxa-nonprod/school-provision/munaxa-demo:ADMIN_EMAIL::"
    }
    error_message = "It reads the pinned School app URL and the administrator's address from the one-run secret only."
  }
  assert {
    condition = [for s in jsondecode(aws_iam_role_policy.school_provision_execution[0].policy).Statement : s.Resource if s.Sid == "ReadAppUrlAndOneRunSecret"][0] == [
      "arn:aws:secretsmanager:eu-central-1:229251310592:secret:munaxa-nonprod/school-api-AbCdEf",
      "arn:aws:secretsmanager:eu-central-1:229251310592:secret:munaxa-nonprod/school-provision/munaxa-demo-??????",
    ]
    error_message = "Its execution role reads only those two secrets."
  }
}

run "school_provision_invites_and_reconnects_through_identity" {
  command = plan

  override_resource {
    target          = aws_secretsmanager_secret.service["school-api"]
    override_during = plan
    values          = { arn = "arn:aws:secretsmanager:eu-central-1:229251310592:secret:munaxa-nonprod/school-api-AbCdEf" }
  }
  override_resource {
    target          = aws_kms_key.data
    override_during = plan
    values          = { arn = "arn:aws:kms:eu-central-1:229251310592:key/00000000-0000-4000-8000-00000000000d" }
  }
  override_resource {
    target          = aws_cloudwatch_log_group.ops
    override_during = plan
    values          = { arn = "arn:aws:logs:eu-central-1:229251310592:log-group:/munaxa/nonprod/ops" }
  }

  variables {
    secret_version_ids       = { school-api = "00000000-0000-4000-8000-000000000005" }
    identity_security_config = { mfa_primary_kid = "nonprod-2026-11", mfa_policy = "off" }
    identity_oidc_clients = [
      { client_id = "school-munaxa-demo", organisation = "munaxa-test-school", redirect_uris = ["https://school.test.munaxa.com/api/v1/auth/identity/callback"] },
    ]
    school_identity_sign_in = [{ school = "munaxa-demo", client_id = "school-munaxa-demo", organisation = "munaxa-test-school" }]
    school_provision        = { slug = "munaxa-demo", name = "Munaxa Demo School", invite_admin = true, reconnect_admin = true }
    images = {
      school_api = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-school/api@sha256:0000000000000000000000000000000000000000000000000000000000000000"
    }
  }

  assert {
    condition = {
      for e in jsondecode(aws_ecs_task_definition.school_provision[0].container_definitions)[0].environment : e.name => e.value
      } == {
      NODE_ENV                 = "production"
      SCHOOL_SLUG              = "munaxa-demo"
      SCHOOL_NAME              = "Munaxa Demo School"
      APPLY                    = "yes"
      IDENTITY_SIGN_IN         = "enabled"
      IDENTITY_ISSUER          = "https://${var.hosts.identity}"
      IDENTITY_SIGN_IN_CLIENTS = "munaxa-demo|school-munaxa-demo|munaxa-test-school"
      IDENTITY_PUBLIC_KEYS     = var.identity_public_keys
      INVITE_ADMIN             = "yes"
      ADMIN_RECONNECT          = "yes"
    }
    error_message = "It gets School's own Identity settings (the API's values) and the two switches."
  }
  assert {
    condition = {
      for s in jsondecode(aws_ecs_task_definition.school_provision[0].container_definitions)[0].secrets : s.name => s.valueFrom
      } == {
      DATABASE_URL                    = "arn:aws:secretsmanager:eu-central-1:229251310592:secret:munaxa-nonprod/school-api-AbCdEf:DATABASE_URL::00000000-0000-4000-8000-000000000005"
      ADMIN_EMAIL                     = "arn:aws:secretsmanager:eu-central-1:229251310592:secret:munaxa-nonprod/school-provision/munaxa-demo:ADMIN_EMAIL::"
      IDENTITY_SIGN_IN_CLIENT_SECRETS = "arn:aws:secretsmanager:eu-central-1:229251310592:secret:munaxa-nonprod/school-api-AbCdEf:IDENTITY_SIGN_IN_CLIENT_SECRETS::00000000-0000-4000-8000-000000000005"
    }
    error_message = "The school's client secret comes from the same pinned school-api version the API runs."
  }
  assert {
    condition = [for s in jsondecode(aws_iam_role_policy.school_provision_execution[0].policy).Statement : s.Resource if s.Sid == "ReadAppUrlAndOneRunSecret"][0] == [
      "arn:aws:secretsmanager:eu-central-1:229251310592:secret:munaxa-nonprod/school-api-AbCdEf",
      "arn:aws:secretsmanager:eu-central-1:229251310592:secret:munaxa-nonprod/school-provision/munaxa-demo-??????",
    ]
    error_message = "Its execution role still reads only those two secrets."
  }
}

run "school_provision_switches_need_munaxa_sign_in" {
  command = plan
  variables {
    school_provision = { slug = "munaxa-demo", name = "Munaxa Demo School", invite_admin = true, reconnect_admin = true }
  }
  assert {
    condition     = local.school_provision_munaxa == false
    error_message = "A school that does not sign in with Munaxa here is neither invited nor reconnected."
  }
}

run "school_provision_refuses_a_bad_slug" {
  command = plan
  variables {
    school_provision = { slug = "Munaxa Demo", name = "x" }
  }
  expect_failures = [var.school_provision]
}

# --- Munaxa sign-in only (owner decision 26 Nov 2026; munaxa-school#33, munaxa-docs#193) ----------

run "password_sign_in_stays_on_without_identity" {
  command = plan

  assert {
    condition     = local.docs_password_sign_in == "enabled"
    error_message = "Docs keeps passwords until Identity has a Docs client."
  }
}

run "docs_munaxa_only_once_identity_has_a_docs_client" {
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
    identity_oidc_clients = [
      { client_id = "docs-acme", organisation = "acme", redirect_uris = ["https://docs.test.munaxa.com/auth/federation/callback"] },
    ]
  }

  assert {
    condition     = local.docs_password_sign_in == "disabled"
    error_message = "With a Docs client, Docs staff sign in with Munaxa."
  }
}

run "emergency_lets_administrators_use_passwords" {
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
    identity_oidc_clients = [
      { client_id = "docs-acme", organisation = "acme", redirect_uris = ["https://docs.test.munaxa.com/auth/federation/callback"] },
      { client_id = "school-al-noor", organisation = "al-noor", redirect_uris = ["https://school.test.munaxa.com/api/v1/auth/identity/callback"] },
    ]
    school_identity_sign_in    = [{ school = "al-noor", client_id = "school-al-noor", organisation = "al-noor" }]
    password_sign_in_emergency = true
  }

  assert {
    condition     = local.docs_password_sign_in == "emergency" && local.school_identity_environment["STAFF_PASSWORD_SIGN_IN"] == "emergency"
    error_message = "The emergency switch reaches both Docs and School."
  }
}

# --- Self-service password reset (identity-email.tf; report 2026-11-29-identity-self-service-password-reset)

run "identity_email_on_enables_reset_with_resend" {
  command = plan

  override_resource {
    target          = aws_secretsmanager_secret.service["identity"]
    override_during = plan
    values          = { arn = "arn:aws:secretsmanager:eu-central-1:229251310592:secret:munaxa-nonprod/identity-AbCdEf" }
  }

  variables {
    secret_version_ids = { identity = "00000000-0000-4000-8000-000000000002" }
    images = {
      identity_api     = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-identity/api@sha256:cccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccc"
      identity_migrate = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-identity/migrate@sha256:dddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddd"
    }
    identity_security_config = {
      mfa_primary_kid = "nonprod-2026-11"
      mfa_policy      = "off"
    }
    identity_email_config = {
      from_address = "no-reply@notify.munaxa.com"
    }
  }

  assert {
    condition = {
      for e in jsondecode(module.identity[0].task_definition_container_definitions)[0].environment : e.name => e.value
      if startswith(e.name, "IDENTITY_PASSWORD_RESET") || startswith(e.name, "IDENTITY_EMAIL_")
      } == {
      IDENTITY_PASSWORD_RESET     = "enabled"
      IDENTITY_PASSWORD_RESET_URL = "https://id.test.munaxa.com/api/auth/password/reset"
      IDENTITY_EMAIL_TRANSPORT    = "resend"
      IDENTITY_EMAIL_FROM         = "no-reply@notify.munaxa.com"
      IDENTITY_EMAIL_FROM_NAME    = "Munaxa"
    }
    error_message = "With identity_email_config, reset is enabled with Resend and the reset page on Identity's own origin."
  }
  assert {
    condition     = length([for e in jsondecode(module.identity[0].task_definition_container_definitions)[0].environment : e if e.name == "IDENTITY_PASSWORD_RESET"]) == 1
    error_message = "IDENTITY_PASSWORD_RESET appears once: the email settings replace the hardened default, never duplicate it."
  }
  assert {
    condition     = contains(split(",", { for e in jsondecode(module.identity[0].task_definition_container_definitions)[0].environment : e.name => e.value }["CSRF_TRUSTED_ORIGINS"]), "https://id.test.munaxa.com")
    error_message = "The reset page's origin is trusted, or Identity refuses the reset URL at startup."
  }
  assert {
    condition = {
      for s in jsondecode(module.identity[0].task_definition_container_definitions)[0].secrets : s.name => s.valueFrom
    }["IDENTITY_EMAIL_RESEND_API_KEY"] == "arn:aws:secretsmanager:eu-central-1:229251310592:secret:munaxa-nonprod/identity-AbCdEf:IDENTITY_EMAIL_RESEND_API_KEY::00000000-0000-4000-8000-000000000002"
    error_message = "The Resend key comes from its own JSON key of the identity bundle, at the pinned version."
  }
  assert {
    condition     = !contains([for e in jsondecode(module.identity[0].task_definition_container_definitions)[0].environment : e.name], "IDENTITY_EMAIL_RESEND_API_KEY")
    error_message = "The Resend key is never a plain environment value."
  }
  assert {
    condition     = module.identity[0].task_role_arn == null
    error_message = "Resend needs no AWS permission: no task role."
  }
}

run "identity_email_off_keeps_reset_disabled" {
  command = plan

  override_resource {
    target          = aws_secretsmanager_secret.service["identity"]
    override_during = plan
    values          = { arn = "arn:aws:secretsmanager:eu-central-1:229251310592:secret:munaxa-nonprod/identity-AbCdEf" }
  }

  variables {
    secret_version_ids = { identity = "00000000-0000-4000-8000-000000000002" }
    images = {
      identity_api     = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-identity/api@sha256:cccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccc"
      identity_migrate = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-identity/migrate@sha256:dddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddd"
    }
    identity_security_config = {
      mfa_primary_kid = "nonprod-2026-11"
      mfa_policy      = "off"
    }
  }

  assert {
    condition     = !strcontains(module.identity[0].task_definition_container_definitions, "IDENTITY_EMAIL_") && !contains(local.secret_keys["identity"], "IDENTITY_EMAIL_RESEND_API_KEY")
    error_message = "Without identity_email_config there is no email setting and no Resend key in the bundle contract."
  }
  assert {
    condition     = { for e in jsondecode(module.identity[0].task_definition_container_definitions)[0].environment : e.name => e.value }["IDENTITY_PASSWORD_RESET"] == "disabled"
    error_message = "Without identity_email_config reset stays disabled."
  }
}

run "identity_email_needs_the_hardened_identity" {
  command = plan

  variables {
    identity_email_config = {
      from_address = "no-reply@notify.munaxa.com"
    }
  }

  expect_failures = [var.identity_email_config]
}

run "identity_email_refuses_a_header_breaking_display_name" {
  command = plan

  variables {
    identity_security_config = {
      mfa_primary_kid = "nonprod-2026-11"
      mfa_policy      = "off"
    }
    identity_email_config = {
      from_address = "no-reply@notify.munaxa.com"
      from_name    = "Munaxa <x@evil.example>"
    }
  }

  expect_failures = [var.identity_email_config]
}

# Native app sign-in (identity-native-sign-in.tf): off by default, and refused when it could not
# start or would have no client.
run "native_sign_in_without_the_hardened_image_is_refused" {
  command = plan
  variables {
    identity_native_sign_in = "enabled"
    identity_native_clients = [{ id = "work-mobile", redirect_uris = ["https://work.example.com/app/signed-in"] }]
  }
  expect_failures = [var.identity_native_sign_in]
}

run "native_sign_in_without_a_client_is_refused" {
  command = plan
  variables {
    identity_security_config = { mfa_primary_kid = "nonprod-2026-11", mfa_policy = "off" }
    identity_native_sign_in  = "enabled"
  }
  expect_failures = [var.identity_native_sign_in]
}

run "native_client_with_a_plain_http_redirect_is_refused" {
  command = plan
  variables {
    identity_native_clients = [{ id = "work-mobile", redirect_uris = ["http://work.example.com/cb"] }]
  }
  expect_failures = [var.identity_native_clients]
}

# Work security review 02, S2-9: any app on a device can register a private-use scheme, so a
# production Identity takes claimed https links only, and the stack refuses a scheme up front.
run "native_client_with_a_private_use_scheme_is_refused" {
  command = plan
  variables {
    identity_native_clients = [{ id = "work-mobile", redirect_uris = ["com.munaxa.work:/signed-in"] }]
  }
  expect_failures = [var.identity_native_clients]
}

# The School staff apps' sign-in, exchanged by School's server (Identity ADR-0013): the third part of
# IDENTITY_NATIVE_CLIENTS names the exchange client, and only a configured OIDC client may be named.
run "native_client_names_its_exchange_client" {
  command = plan
  variables {
    identity_security_config = { mfa_primary_kid = "nonprod-2026-11", mfa_policy = "off" }
    identity_native_sign_in  = "enabled"
    identity_oidc_clients = [{
      client_id     = "school-munaxa-demo"
      organisation  = "munaxa-group"
      redirect_uris = ["https://school.test.munaxa.com/api/v1/auth/identity/callback"]
    }]
    identity_native_clients = [
      { id = "work-mobile", redirect_uris = ["https://work.test.munaxa.com/app/signed-in"] },
      { id = "school-mobile", redirect_uris = ["https://school.test.munaxa.com/app/signed-in"], exchange_clients = ["school-munaxa-demo"] },
    ]
  }
  assert {
    condition     = local.identity_native_environment.IDENTITY_NATIVE_CLIENTS == "work-mobile|https://work.test.munaxa.com/app/signed-in;school-mobile|https://school.test.munaxa.com/app/signed-in|school-munaxa-demo"
    error_message = "A client without exchange clients keeps two parts; one with them gets a third."
  }
}

run "native_exchange_client_must_be_an_oidc_client" {
  command = plan
  variables {
    identity_native_clients = [{ id = "school-mobile", redirect_uris = ["https://school.example.com/app/signed-in"], exchange_clients = ["school-unknown"] }]
  }
  expect_failures = [var.identity_native_clients]
}

# The Work Android app's App Link keys (identity-native-sign-in.tf): only keytool-shaped SHA-256
# fingerprints are published, so a typo cannot vouch for a key nobody meant to trust.
run "work_mobile_android_key_must_be_a_sha256_fingerprint" {
  command = plan
  variables {
    work_mobile_android_sha256 = ["27:90:29:2d:90:58"]
  }
  expect_failures = [var.work_mobile_android_sha256]
}

run "work_mobile_android_key_reaches_work_admin_only_when_set" {
  command = plan
  variables {
    work_mobile_android_sha256 = ["27:90:29:2D:90:58:BF:C0:02:43:AA:E5:D5:5E:D2:43:26:61:C2:7E:71:4A:1E:B7:6B:A8:55:F7:FC:B0:3D:7F"]
  }
  assert {
    condition     = local.work_mobile_environment.WORK_MOBILE_ANDROID_SHA256 == "27:90:29:2D:90:58:BF:C0:02:43:AA:E5:D5:5E:D2:43:26:61:C2:7E:71:4A:1E:B7:6B:A8:55:F7:FC:B0:3D:7F"
    error_message = "The configured fingerprint reaches Work admin's environment."
  }
}

run "work_mobile_testing_key_is_refused_outside_nonprod" {
  command = plan
  variables {
    environment                = "prod"
    vpc_cidr                   = "10.131.0.0/16"
    valkey_image               = "" # production runs no cache sidecar (identity-cache.tftest.hcl)
    work_mobile_android_sha256 = ["27:90:29:2D:90:58:BF:C0:02:43:AA:E5:D5:5E:D2:43:26:61:C2:7E:71:4A:1E:B7:6B:A8:55:F7:FC:B0:3D:7F"]
  }
  expect_failures = [var.work_mobile_android_sha256]
}
