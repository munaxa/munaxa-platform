# Plan-only tests with a mocked AWS provider: no credentials, no AWS call. They check that each
# environment has its own CI role and deployer (R-17), and that the deployer is refused Docs
# Production (P9), the other environment and any other project (N-2); that its writes are an
# allow-list by name or by its own tags, never a bare service:* on "*" (B2 / TD-14); that each
# environment has its own workload boundary (H-1); that the state key and bucket are protected
# (H-2); and that Testing sessions have their own narrow CI role and deployer (H-3).
#
#   terraform init -backend=false && terraform test

mock_provider "aws" {
  mock_data "aws_iam_openid_connect_provider" {
    defaults = {
      arn = "arn:aws:iam::229251310592:oidc-provider/token.actions.githubusercontent.com"
    }
  }
  # The state bucket's ARN is named in the deployer policy; give it one at plan time.
  override_resource {
    target          = aws_s3_bucket.state
    override_during = plan
    values          = { arn = "arn:aws:s3:::munaxa-shared-tfstate-229251310592" }
  }
  override_resource {
    target          = aws_kms_key.state
    override_during = plan
    values          = { arn = "arn:aws:kms:eu-central-1:229251310592:key/00000000-0000-0000-0000-000000000000" }
  }
  # The maps bucket policy names the distribution's ARN (maps.tf); give it one at plan time.
  override_resource {
    target          = aws_cloudfront_distribution.maps
    override_during = plan
    values          = { arn = "arn:aws:cloudfront::229251310592:distribution/EMAPS0000000", domain_name = "d0000000000000.cloudfront.net" }
  }
  override_resource {
    target          = aws_s3_bucket.maps
    override_during = plan
    values          = { arn = "arn:aws:s3:::munaxa-shared-maps-229251310592", id = "munaxa-shared-maps-229251310592", bucket_regional_domain_name = "munaxa-shared-maps-229251310592.s3.eu-central-1.amazonaws.com" }
  }
  override_resource {
    target          = aws_iam_policy.deployer_read
    override_during = plan
    values          = { arn = "arn:aws:iam::229251310592:policy/munaxa-shared/bootstrap/munaxa-shared-deployer-read" }
  }
  override_resource {
    target          = aws_iam_policy.deployer_session_read["nonprod"]
    override_during = plan
    values          = { arn = "arn:aws:iam::229251310592:policy/munaxa-shared/bootstrap/munaxa-shared-deployer-nonprod-session-read" }
  }
  # iam_testing_cd.tf imports these (applied through the connector first); a mock provider cannot
  # import, so they are overridden instead.
  override_resource {
    target          = aws_iam_role.ci_testing_cd
    override_during = plan
    values          = { arn = "arn:aws:iam::229251310592:role/munaxa-shared/bootstrap/munaxa-shared-ci-nonprod-cd", id = "munaxa-shared-ci-nonprod-cd", name = "munaxa-shared-ci-nonprod-cd" }
  }
  override_resource {
    target          = aws_iam_role.deployer_testing_cd
    override_during = plan
    values          = { arn = "arn:aws:iam::229251310592:role/munaxa-shared/bootstrap/munaxa-shared-deployer-nonprod-cd", id = "munaxa-shared-deployer-nonprod-cd", name = "munaxa-shared-deployer-nonprod-cd" }
  }
  override_resource {
    target          = aws_iam_policy.deployer_testing_cd
    override_during = plan
    values          = { arn = "arn:aws:iam::229251310592:policy/munaxa-shared/bootstrap/munaxa-shared-deployer-nonprod-cd", id = "arn:aws:iam::229251310592:policy/munaxa-shared/bootstrap/munaxa-shared-deployer-nonprod-cd", policy = "{}" }
  }
  override_resource {
    target          = aws_iam_policy.deployer_session_edge
    override_during = plan
    values          = { arn = "arn:aws:iam::229251310592:policy/munaxa-shared/bootstrap/munaxa-shared-deployer-nonprod-session-edge", id = "arn:aws:iam::229251310592:policy/munaxa-shared/bootstrap/munaxa-shared-deployer-nonprod-session-edge", policy = "{}" }
  }
  override_resource {
    target          = aws_iam_role_policy_attachment.deployer_testing_cd["cd"]
    override_during = plan
    values          = { id = "munaxa-shared-deployer-nonprod-cd/cd", role = "munaxa-shared-deployer-nonprod-cd", policy_arn = "arn:aws:iam::229251310592:policy/munaxa-shared/bootstrap/cd" }
  }
  override_resource {
    target          = aws_iam_role_policy_attachment.deployer_testing_cd["read"]
    override_during = plan
    values          = { id = "munaxa-shared-deployer-nonprod-cd/read", role = "munaxa-shared-deployer-nonprod-cd", policy_arn = "arn:aws:iam::229251310592:policy/munaxa-shared/bootstrap/read" }
  }
  override_resource {
    target          = aws_iam_role_policy_attachment.deployer_testing_cd["refresh"]
    override_during = plan
    values          = { id = "munaxa-shared-deployer-nonprod-cd/refresh", role = "munaxa-shared-deployer-nonprod-cd", policy_arn = "arn:aws:iam::229251310592:policy/munaxa-shared/bootstrap/refresh" }
  }
  override_resource {
    target          = aws_iam_role_policy_attachment.deployer_session_edge
    override_during = plan
    values          = { id = "munaxa-shared-deployer-nonprod-session/arn", role = "munaxa-shared-deployer-nonprod-session", policy_arn = "arn:aws:iam::229251310592:policy/munaxa-shared/bootstrap/munaxa-shared-deployer-nonprod-session-edge" }
  }
  override_resource {
    target          = aws_ecr_repository.image["munaxa-work/employee-portal"]
    override_during = plan
    values          = { arn = "arn:aws:ecr:eu-central-1:229251310592:repository/munaxa-work/employee-portal", id = "munaxa-work/employee-portal", name = "munaxa-work/employee-portal", repository_url = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-work/employee-portal" }
  }
  override_resource {
    target          = aws_ecr_lifecycle_policy.image["munaxa-work/employee-portal"]
    override_during = plan
    values          = { id = "munaxa-work/employee-portal", repository = "munaxa-work/employee-portal", policy = "{\"rules\":[{\"rulePriority\":1,\"description\":\"Untagged layers after 7 days\",\"selection\":{\"tagStatus\":\"untagged\",\"countType\":\"sinceImagePushed\",\"countUnit\":\"days\",\"countNumber\":7},\"action\":{\"type\":\"expire\"}},{\"rulePriority\":2,\"description\":\"Keep the last 30 Testing images\",\"selection\":{\"tagStatus\":\"tagged\",\"tagPatternList\":[\"testing-*\"],\"countType\":\"imageCountMoreThan\",\"countNumber\":30},\"action\":{\"type\":\"expire\"}},{\"rulePriority\":3,\"description\":\"Keep the last 20 release images (rollback targets)\",\"selection\":{\"tagStatus\":\"tagged\",\"tagPatternList\":[\"sha-*\"],\"countType\":\"imageCountMoreThan\",\"countNumber\":20},\"action\":{\"type\":\"expire\"}}]}" }
  }
  override_resource {
    target          = aws_ecr_repository.image["munaxa-work/manager-portal"]
    override_during = plan
    values          = { arn = "arn:aws:ecr:eu-central-1:229251310592:repository/munaxa-work/manager-portal", id = "munaxa-work/manager-portal", name = "munaxa-work/manager-portal", repository_url = "229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-work/manager-portal" }
  }
  override_resource {
    target          = aws_ecr_lifecycle_policy.image["munaxa-work/manager-portal"]
    override_during = plan
    values          = { id = "munaxa-work/manager-portal", repository = "munaxa-work/manager-portal", policy = "{\"rules\":[{\"rulePriority\":1,\"description\":\"Untagged layers after 7 days\",\"selection\":{\"tagStatus\":\"untagged\",\"countType\":\"sinceImagePushed\",\"countUnit\":\"days\",\"countNumber\":7},\"action\":{\"type\":\"expire\"}},{\"rulePriority\":2,\"description\":\"Keep the last 30 Testing images\",\"selection\":{\"tagStatus\":\"tagged\",\"tagPatternList\":[\"testing-*\"],\"countType\":\"imageCountMoreThan\",\"countNumber\":30},\"action\":{\"type\":\"expire\"}},{\"rulePriority\":3,\"description\":\"Keep the last 20 release images (rollback targets)\",\"selection\":{\"tagStatus\":\"tagged\",\"tagPatternList\":[\"sha-*\"],\"countType\":\"imageCountMoreThan\",\"countNumber\":20},\"action\":{\"type\":\"expire\"}}]}" }
  }
  mock_data "aws_iam_policy_document" {
    defaults = {
      json = "{\"Version\":\"2012-10-17\",\"Statement\":[{\"Effect\":\"Allow\",\"Action\":\"sts:AssumeRole\",\"Principal\":{\"Service\":\"ecs-tasks.amazonaws.com\"}}]}"
    }
  }
}

# maps.tf's certificate is in us-east-1 (CloudFront).
mock_provider "aws" {
  alias = "us_east_1"
}

run "one_ci_role_and_one_deployer_per_environment" {
  command = plan

  assert {
    condition     = toset(keys(aws_iam_role.ci)) == toset(["nonprod", "prod"]) && toset(keys(aws_iam_role.deployer)) == toset(["nonprod", "prod"])
    error_message = "nonprod and prod each have a CI role and a deployer."
  }

  assert {
    condition     = aws_iam_role.ci["nonprod"].name == "munaxa-shared-ci-nonprod" && aws_iam_role.deployer["prod"].name == "munaxa-shared-deployer-prod"
    error_message = "Role names carry their environment."
  }

  assert {
    condition     = length(aws_ecr_repository.image) == 13 && length(aws_ecr_lifecycle_policy.image) == 13 && length(aws_iam_role.publisher) == 4
    error_message = "Bootstrap creates 13 ECR repositories with lifecycle policies and four image publishers (the 11 of README G2 plus the two Work portals, 6 Dec 2026)."
  }

  assert {
    condition = toset(flatten([
      for s in data.aws_iam_policy_document.ci_trust["nonprod"].statement : [
        for c in s.condition : c.values if c.variable == "token.actions.githubusercontent.com:sub"
      ]
      ])) == toset([
      "repo:munaxa@311481412/munaxa-platform@1318353961:environment:aws-nonprod",
    ])
    error_message = "The nonprod CI role trusts only aws-nonprod (Testing sessions have their own role, H-3)."
  }

  assert {
    condition = toset(flatten([
      for s in data.aws_iam_policy_document.ci_session_trust["nonprod"].statement : [
        for c in s.condition : c.values if c.variable == "token.actions.githubusercontent.com:sub"
      ]
      ])) == toset([
      "repo:munaxa@311481412/munaxa-platform@1318353961:environment:aws-nonprod-session",
    ]) && toset(keys(aws_iam_role.ci_session)) == toset(["nonprod"]) && toset(keys(aws_iam_role.deployer_session)) == toset(["nonprod"])
    error_message = "Only nonprod has a session CI role, and it trusts only aws-nonprod-session."
  }

  assert {
    condition = toset(flatten([
      for s in data.aws_iam_policy_document.ci_trust["prod"].statement : [
        for c in s.condition : c.values if c.variable == "token.actions.githubusercontent.com:sub"
      ]
    ])) == toset(["repo:munaxa@311481412/munaxa-platform@1318353961:environment:aws-prod"])
    error_message = "The prod CI role trusts only aws-prod."
  }
}

run "the_deployer_never_reaches_docs_production_or_the_other_environment" {
  command = plan

  assert {
    condition = alltrue([
      for env in ["nonprod", "prod"] : length(setsubtract(
        ["NeverMunaxaDocsOrBootstrap", "NeverMunaxaDocsProductionByTag", "NeverTagAsMunaxaDocs", "NeverTheOtherEnvironmentByTag", "NeverCreateForTheOtherEnvironment", "NeverTheOtherEnvironmentByName"],
        [for s in data.aws_iam_policy_document.deployer[env].statement : s.sid if s.effect == "Deny"]
      )) == 0
    ])
    error_message = "Every deployer denies Docs Production (by name and by tag) and the other environment."
  }

  assert {
    condition = one(flatten([
      for s in data.aws_iam_policy_document.deployer["nonprod"].statement : [
        for c in s.condition : c.values if c.variable == "aws:ResourceTag/Project"
      ] if s.sid == "NeverMunaxaDocsProductionByTag"
    ])) == "MunaxaDocs"
    error_message = "P9: anything tagged Project = MunaxaDocs is denied."
  }

  assert {
    condition = one(flatten([
      for s in data.aws_iam_policy_document.deployer["nonprod"].statement : [
        for c in s.condition : c.values if c.variable == "aws:ResourceTag/Environment"
      ] if s.sid == "NeverTheOtherEnvironmentByTag"
    ])) == "prod"
    error_message = "The nonprod deployer is denied what is tagged prod."
  }

  assert {
    condition = alltrue([
      for s in data.aws_iam_policy_document.deployer["nonprod"].statement :
      s.resources == toset(["arn:aws:s3:::munaxa-shared-tfstate-229251310592/nonprod/*"]) if s.effect != "Deny" && s.sid == "State"
    ])
    error_message = "The nonprod deployer reads and writes nonprod state only."
  }

  assert {
    condition = contains(one([
      for s in data.aws_iam_policy_document.deployer["nonprod"].statement : s.resources if s.sid == "NeverTheOtherEnvironmentByName"
    ]), "arn:aws:s3:::munaxa-shared-tfstate-229251310592/prod/*")
    error_message = "The nonprod deployer is denied prod state by name."
  }
}

run "the_deployer_never_reaches_another_project" {
  command = plan

  assert {
    condition = alltrue([
      for env in ["nonprod", "prod"] : length(setsubtract(
        ["NeverAnotherProjectByTag", "NeverTagForAnotherProject"],
        [for s in data.aws_iam_policy_document.deployer[env].statement : s.sid if s.effect == "Deny"]
      )) == 0
    ])
    error_message = "N-2: every deployer denies other projects by tag."
  }

  assert {
    condition = one(flatten([
      for s in data.aws_iam_policy_document.deployer["prod"].statement : [
        for c in s.condition : c.values if c.variable == "aws:ResourceTag/Project" && c.test == "StringNotEquals"
      ] if s.sid == "NeverAnotherProjectByTag"
    ])) == "munaxa"
    error_message = "N-2: anything tagged with a Project other than munaxa is denied."
  }

  assert {
    condition = one(flatten([
      for s in data.aws_iam_policy_document.deployer["nonprod"].statement : [
        for c in s.condition : c.values if c.variable == "aws:RequestTag/Project" && c.test == "StringNotEquals"
      ] if s.sid == "NeverTagForAnotherProject"
    ])) == "munaxa"
    error_message = "N-2: the deployer may not create or tag a resource for another project."
  }

  assert {
    condition = alltrue(flatten([
      for env in ["nonprod", "prod"] : [
        for s in data.aws_iam_policy_document.deployer[env].statement : anytrue([
          for c in s.condition : c.test == "Null" && c.values == tolist(["false"]) && c.variable == (s.sid == "NeverAnotherProjectByTag" ? "aws:ResourceTag/Project" : "aws:RequestTag/Project")
        ]) if contains(["NeverAnotherProjectByTag", "NeverTagForAnotherProject"], s.sid)
      ]
    ]))
    error_message = "N-2: a missing Project tag must not match the deny (StringNotEquals is true on a missing key)."
  }
}

run "testing_has_its_own_budget" {
  command = plan

  assert {
    condition     = aws_budgets_budget.testing.limit_amount == "50" && one(aws_budgets_budget.testing.cost_filter).values == tolist(["user:Environment$nonprod"])
    error_message = "Testing has a US$50 budget on its Environment = nonprod tag, beside the account budget."
  }

  assert {
    condition     = aws_budgets_budget.account.limit_amount == "50"
    error_message = "The account budget is unchanged."
  }
}

run "b2_writes_are_an_allow_list_not_tag_denies" {
  command = plan

  # No allow grants a whole service's writes on "*" without a condition (the old StackServices).
  assert {
    condition = alltrue(flatten([
      for env in ["nonprod", "prod"] : [
        for s in concat(data.aws_iam_policy_document.deployer_allow[env].statement, data.aws_iam_policy_document.deployer_allow_tagged[env].statement, data.aws_iam_policy_document.deployer[env].statement) :
        length(s.condition) > 0 || !contains(s.resources, "*") || length(setintersection(s.actions, ["ec2:*", "elasticloadbalancing:*", "ecs:*", "rds:*", "logs:*", "acm:*", "servicediscovery:*", "scheduler:*", "cloudwatch:*", "kms:PutKeyPolicy", "kms:ScheduleKeyDeletion", "kms:CreateGrant"])) == 0
        if s.effect != "Deny" # effect is unset (Allow) in the configuration
      ]
    ]))
    error_message = "B2: no service-wide write on \"*\" without a condition."
  }

  # Allow statements on "*" with no condition are only the residual Cloud Map zone calls.
  assert {
    condition = alltrue(flatten([
      for env in ["nonprod", "prod"] : [
        for s in concat(data.aws_iam_policy_document.deployer_allow[env].statement, data.aws_iam_policy_document.deployer_allow_tagged[env].statement) :
        s.sid == "CloudMapPrivateZone" if s.effect != "Deny" && contains(s.resources, "*") && length(s.condition) == 0
      ]
    ]))
    error_message = "B2: the only unconditioned allow on \"*\" is the documented Cloud Map zone residual."
  }

  # Writes by tag need BOTH the Project and the Environment tag, as an allow (StringEquals).
  assert {
    condition = alltrue([
      for env in ["nonprod", "prod"] : alltrue([
        for s in data.aws_iam_policy_document.deployer_allow_tagged[env].statement : (
          anytrue([for c in s.condition : c.test == "StringEquals" && c.values == tolist(["munaxa"]) && contains(["aws:ResourceTag/Project", "aws:RequestTag/Project"], c.variable)]) &&
          anytrue([for c in s.condition : c.test == "StringEquals" && c.values == tolist([env]) && contains(["aws:ResourceTag/Environment", "aws:RequestTag/Environment"], c.variable)])
        )
      ])
    ])
    error_message = "B2: every tag-scoped allow requires Project = munaxa and Environment = <env> (StringEquals)."
  }

  # Each EC2 create statement creates one resource type only, so a parent (a VPC, a security
  # group) is never admitted by the request tags of its child.
  assert {
    condition = alltrue([
      for s in data.aws_iam_policy_document.deployer_allow_tagged["nonprod"].statement :
      length(s.resources) == 1 && can(regex("^arn:aws:ec2:eu-central-1:229251310592:[a-z-]+/\\*$", one(s.resources))) if startswith(s.sid, "Ec2Create")
    ]) && length([for s in data.aws_iam_policy_document.deployer_allow_tagged["nonprod"].statement : s if startswith(s.sid, "Ec2Create")]) == 7
    error_message = "B2: seven EC2 create statements, each on one resource type."
  }

  # Writes by name use this environment's names only.
  assert {
    condition = alltrue([
      for env in ["nonprod", "prod"] : alltrue([
        for r in one([for s in data.aws_iam_policy_document.deployer_allow[env].statement : s.resources if s.sid == "OwnNames"]) :
        strcontains(r, "munaxa-${env}") || strcontains(r, "/munaxa/${env}/")
      ])
    ])
    error_message = "B2: OwnNames lists only the environment's own names."
  }

  # Every create that takes tags must carry Project and Environment (M-1).
  assert {
    condition = alltrue([
      for env in ["nonprod", "prod"] : length(setsubtract(["CreatesCarryProjectTag", "CreatesCarryEnvironmentTag", "NeverAccountSettingsOrSharing", "NeverProtectedVpcs", "NeverInProtectedVpcs", "ProtectStateKeyAndBucket"],
      [for s in data.aws_iam_policy_document.deployer[env].statement : s.sid if s.effect == "Deny"])) == 0
    ])
    error_message = "M-1/H-2: the create-tag, account-settings, protected-VPC and state guardrails exist on both deployers."
  }

  # G3 recovery: the create-tag denies never apply to the EC2 parents of a create (VPC, subnet,
  # security group, route table), where EC2 puts no request tags in the context; everything
  # else they cover, including the created VPC endpoint and internet gateway, stays denied.
  assert {
    condition = alltrue(flatten([
      for env in ["nonprod", "prod"] : [
        for s in data.aws_iam_policy_document.deployer[env].statement :
        s.resources == null && toset(s.not_resources) == toset([
          "arn:aws:ec2:eu-central-1:229251310592:vpc/*",
          "arn:aws:ec2:eu-central-1:229251310592:subnet/*",
          "arn:aws:ec2:eu-central-1:229251310592:security-group/*",
          "arn:aws:ec2:eu-central-1:229251310592:route-table/*",
        ]) && contains(s.actions, "ec2:CreateSubnet") && contains(s.actions, "rds:CreateDBInstance")
        if contains(["CreatesCarryProjectTag", "CreatesCarryEnvironmentTag"], s.sid)
      ]
    ]))
    error_message = "G3 recovery: CreatesCarry* exclude exactly the four EC2 parent types and still cover every tagged create."
  }

  assert {
    condition     = contains(one([for s in data.aws_iam_policy_document.deployer["nonprod"].statement : s.actions if s.sid == "NeverAccountSettingsOrSharing"]), "rds:ModifyDBSnapshotAttribute") && contains(one([for s in data.aws_iam_policy_document.deployer["nonprod"].statement : s.actions if s.sid == "NeverAccountSettingsOrSharing"]), "ec2:ModifySnapshotAttribute")
    error_message = "M-1: snapshot sharing is denied."
  }

  assert {
    condition     = contains(one([for s in data.aws_iam_policy_document.deployer["nonprod"].statement : s.resources if s.sid == "NeverMunaxaDocsOrBootstrap"]), "arn:aws:rds:eu-central-1:229251310592:snapshot:munaxa-docs*")
    error_message = "M-1: the kept Docs final snapshot is denied by name."
  }

  assert {
    condition     = contains(one([for s in data.aws_iam_policy_document.deployer["nonprod"].statement : s.resources if s.sid == "NeverProtectedVpcs"]), "arn:aws:ec2:eu-central-1:229251310592:vpc/vpc-0ed30515ad9631ea6")
    error_message = "The account's default VPC is never changed."
  }
}

run "h2_state_key_and_bucket_are_protected" {
  command = plan

  assert {
    condition = alltrue([
      for env in ["nonprod", "prod"] : length(setsubtract(
        ["arn:aws:kms:eu-central-1:229251310592:key/00000000-0000-0000-0000-000000000000", "arn:aws:s3:::munaxa-shared-tfstate-229251310592", "arn:aws:s3:::munaxa-shared-tfstate-229251310592/*"],
        one([for s in data.aws_iam_policy_document.deployer[env].statement : s.resources if s.sid == "ProtectStateKeyAndBucket"])
      )) == 0
    ])
    error_message = "H-2: both deployers are denied everything but state object access on the state key and bucket."
  }

  assert {
    condition = alltrue([
      for a in one([for s in data.aws_iam_policy_document.deployer["nonprod"].statement : s.not_actions if s.sid == "ProtectStateKeyAndBucket"]) :
      contains(["kms:Encrypt", "kms:Decrypt", "kms:GenerateDataKey", "kms:DescribeKey", "s3:ListBucket", "s3:GetObject", "s3:PutObject", "s3:DeleteObject"], a)
    ])
    error_message = "H-2: only state object reads and writes are exempt (no PutKeyPolicy, no ScheduleKeyDeletion, no bucket policy)."
  }

  assert {
    condition = alltrue([
      for env in ["nonprod", "prod"] : length([
        for s in data.aws_iam_policy_document.deployer[env].statement : s.sid
        if s.sid == "NeverSharedAliases" && s.effect == "Deny"
        && length(setsubtract(["kms:CreateAlias", "kms:UpdateAlias", "kms:DeleteAlias"], s.actions)) == 0
        && length(setsubtract(["arn:aws:kms:eu-central-1:229251310592:alias/munaxa-shared-*", "arn:aws:kms:eu-central-1:229251310592:key/00000000-0000-0000-0000-000000000000"], s.resources)) == 0
      ]) == 1
    ])
    error_message = "H-2b: both deployers are denied creating, repointing or deleting a munaxa-shared alias, and any alias on the state key."
  }
}

run "h1_each_environment_has_its_own_boundary" {
  command = plan

  assert {
    condition     = aws_iam_policy.workload_boundary["nonprod"].name == "munaxa-shared-workload-boundary" && aws_iam_policy.workload_boundary["prod"].name == "munaxa-shared-workload-boundary-prod"
    error_message = "H-1: nonprod keeps the boundary name stack/ uses; prod has its own."
  }

  assert {
    condition = alltrue([
      for env in ["nonprod", "prod"] : alltrue([
        for s in jsondecode(aws_iam_policy.workload_boundary[env].policy).Statement :
        !strcontains(jsonencode(s), "munaxa-${local.other_environment[env]}") if s.Effect == "Allow"
      ])
    ])
    error_message = "H-1: a boundary allows nothing named for the other environment."
  }

  assert {
    condition = alltrue([
      for env in ["nonprod", "prod"] : alltrue([
        for s in jsondecode(aws_iam_policy.workload_boundary[env].policy).Statement : alltrue([
          for r in flatten([s.Resource]) : strcontains(r, "munaxa-${env}") || strcontains(r, "/munaxa/${env}/") || r == "*" || endswith(r, "repository/munaxa-*") || endswith(r, "secret:rds!*") || endswith(r, ":key/*") || (env == "nonprod" && r == "arn:aws:geo-routes:eu-central-1::provider/default")
        ]) if s.Effect == "Allow"
      ])
    ])
    error_message = "H-1: every boundary allow names its own environment (or is ECR sign-in/pull, the tag-conditioned RDS secret or keys)."
  }

  assert {
    condition = alltrue([
      for env in ["nonprod", "prod"] : alltrue([
        for s in jsondecode(aws_iam_policy.workload_boundary[env].policy).Statement :
        s.Condition.StringEquals["aws:ResourceTag/Environment"] == env if s.Sid == "OwnKeys"
      ])
    ])
    error_message = "H-1: a boundary decrypts and signs only with its own environment's keys."
  }

  assert {
    condition = alltrue([
      for env in ["nonprod", "prod"] : one(flatten([
        for s in data.aws_iam_policy_document.deployer_allow[env].statement : [
          for c in s.condition : c.values if c.variable == "iam:PermissionsBoundary"
        ] if s.sid == "OwnRolesWithOwnBoundary"
      ])) == "arn:aws:iam::229251310592:policy/munaxa-shared/${aws_iam_policy.workload_boundary[env].name}"
    ])
    error_message = "H-1: a deployer creates roles only with its own environment's boundary."
  }

  assert {
    condition = alltrue([
      for env in ["nonprod", "prod"] : alltrue([
        for s in data.aws_iam_policy_document.deployer_allow[env].statement : alltrue([
          for r in s.resources : r == "arn:aws:iam::229251310592:role/munaxa-shared/munaxa-${env}-*"
        ]) if contains(["OwnRolesWithOwnBoundary", "ManageOwnRoles", "PassOwnRoles"], s.sid)
      ])
    ])
    error_message = "H-1: a deployer creates, changes and passes only roles named for its environment."
  }
}

run "h3_sessions_have_a_narrow_deployer" {
  command = plan

  assert {
    condition = alltrue(flatten([
      for s in data.aws_iam_policy_document.deployer_session["nonprod"].statement : [
        for a in s.actions : !startswith(a, "kms:") && !startswith(a, "secretsmanager:") && !startswith(a, "s3:Put") && !startswith(a, "logs:") && (!startswith(a, "iam:") || a == "iam:PassRole") && !contains(["ec2:*", "ecs:*", "rds:*", "ecs:RegisterTaskDefinition", "ec2:CreateVpc", "ec2:CreateSecurityGroup", "rds:DeleteDBInstance", "rds:ModifyDBInstance"], a)
      ] if s.effect != "Deny" && !contains(["State", "StateList", "StateKey"], s.sid)
    ]))
    error_message = "H-3: the session deployer changes no IAM, KMS, secret, bucket, log, network or database configuration."
  }

  # The session deployer's guardrails are the nonprod deployer's whole document
  # (source_policy_documents). A mocked plan cannot render it; the phase 5 evidence checks the
  # rendered policy (every Deny of the nonprod deployer is in it, unchanged).
  assert {
    condition     = length(data.aws_iam_policy_document.deployer_session["nonprod"].source_policy_documents) == 1
    error_message = "H-3: the session deployer carries the nonprod deployer's guardrails as its source document."
  }

  # Review R10 (phase 6): no security-group rule action is allowed, and all are denied.
  assert {
    condition = alltrue(flatten([
      for s in data.aws_iam_policy_document.deployer_session["nonprod"].statement : [
        for a in s.actions : !strcontains(a, "SecurityGroup") && a != "ec2:*" && a != "*"
      ] if s.effect != "Deny"
    ]))
    error_message = "R10: a session allows no security-group rule action."
  }

  assert {
    condition = length([
      for s in data.aws_iam_policy_document.deployer_session["nonprod"].statement : s.sid
      if s.sid == "SessionNeverSecurityGroupRules" && s.effect == "Deny" && contains(s.resources, "*")
      && length(setsubtract(["ec2:AuthorizeSecurityGroupIngress", "ec2:AuthorizeSecurityGroupEgress", "ec2:RevokeSecurityGroupIngress", "ec2:RevokeSecurityGroupEgress", "ec2:ModifySecurityGroupRules"], s.actions)) == 0
      ]) == 1 && length([
      for s in data.aws_iam_policy_document.deployer_session["nonprod"].statement : s.sid
      if s.sid == "SessionNeverGroupTags" && s.effect == "Deny" && contains(s.resources, "arn:aws:ec2:eu-central-1:229251310592:security-group/*")
    ]) == 1
    error_message = "R10: the session is denied every security-group rule write, and never retags a group."
  }

  assert {
    condition = length([
      for s in data.aws_iam_policy_document.deployer_session["nonprod"].statement : s.sid
      if s.sid == "SessionNeverNetworkPlacement" && s.effect == "Deny" && contains(s.resources, "*")
      && length(setsubtract(["elasticloadbalancing:SetSecurityGroups", "elasticloadbalancing:SetSubnets", "ec2:ModifyNetworkInterfaceAttribute", "ec2:CreateSecurityGroup", "ec2:DeleteSecurityGroup"], s.actions)) == 0
    ]) == 1
    error_message = "P4: the session never moves an ALB, a service or an interface to another group or subnet."
  }

  # Review B-2: a session plan refreshes the whole stack; its extra reads are reads, on nonprod only.
  assert {
    condition = alltrue(flatten([
      for s in data.aws_iam_policy_document.deployer_session_read["nonprod"].statement : concat(
        [for a in s.actions : can(regex(":(Get|List|Describe)", a))],
        [for r in s.resources : strcontains(r, "munaxa-nonprod") || r == "arn:aws:kms:eu-central-1:229251310592:key/*"],
        [s.effect != "Deny"]
      )
    ]))
    error_message = "B-2: the session refresh policy reads only, and only nonprod resources (keys by tag)."
  }

  assert {
    condition = length(setsubtract(
      ["kms:DescribeKey", "kms:GetKeyPolicy", "kms:GetKeyRotationStatus", "kms:ListResourceTags", "secretsmanager:DescribeSecret", "secretsmanager:GetResourcePolicy", "s3:GetBucket*", "s3:GetLifecycleConfiguration", "s3:GetEncryptionConfiguration", "iam:GetRole", "iam:GetRolePolicy", "iam:ListRolePolicies", "iam:ListAttachedRolePolicies"],
      flatten([for s in data.aws_iam_policy_document.deployer_session_read["nonprod"].statement : s.actions])
    )) == 0 && aws_iam_role_policy_attachment.deployer_session_refresh["nonprod"].role == "munaxa-shared-deployer-nonprod-session"
    error_message = "B-2: the session deployer can refresh the persistent layer (keys, secrets, bucket, roles)."
  }
}

run "b1_rds_master_secret_only_through_rds" {
  command = plan

  assert {
    condition = alltrue([
      for env in ["nonprod", "prod"] : length([
        for s in data.aws_iam_policy_document.deployer_allow[env].statement : s.sid
        if s.sid == "RdsMasterSecret" && length(s.condition) == 1 && alltrue([for c in s.condition : c.test == "Bool" && c.variable == "aws:ViaAWSService" && c.values == tolist(["true"])])
        && s.resources == toset(["arn:aws:secretsmanager:eu-central-1:229251310592:secret:rds!*"])
      ]) == 1
    ])
    error_message = "B-1: the RDS master secret is created only by RDS on the deployer's behalf (aws:ViaAWSService, not aws:CalledVia)."
  }

  assert {
    condition = alltrue([
      for env in ["nonprod", "prod"] : alltrue([
        for s in jsondecode(aws_iam_policy.workload_boundary[env].policy).Statement :
        jsonencode(s.Condition) == jsonencode({ StringEquals = { "aws:ResourceTag/Environment" = env, "aws:ResourceTag/Project" = "munaxa" } }) if s.Sid == "OwnRdsMasterSecretByTag"
      ]) && length([for s in jsondecode(aws_iam_policy.workload_boundary[env].policy).Statement : s if s.Sid == "OwnRdsMasterSecretByTag"]) == 1
    ])
    error_message = "N-1: the boundary also admits the RDS master secret by its own environment's tags."
  }

  assert {
    condition = alltrue([
      for env in ["nonprod", "prod"] : length([
        for s in data.aws_iam_policy_document.deployer_allow[env].statement : s.sid
        if s.sid == "SecretsManagerDefaultKeyMetadata" && s.actions == toset(["kms:DescribeKey"]) && length(s.condition) == 0
        && s.resources == toset(["arn:aws:kms:eu-central-1:229251310592:key/033b4382-b443-4527-a34e-41d91b62cfd5"])
      ]) == 1
    ])
    error_message = "G3 recovery: only kms:DescribeKey, only on the AWS managed Secrets Manager key."
  }

  assert {
    condition     = alltrue([for env in ["nonprod", "prod"] : length(data.aws_iam_policy_document.deployer_allow[env].minified_json) <= 6144])
    error_message = "A managed policy holds at most 6,144 characters."
  }
}

# Phase 6 (Agent 5): the nonprod boundary admits the AWS-side Testing backstop (stack/backstop.tf);
# prod's does not.
run "only_the_nonprod_boundary_admits_the_testing_backstop" {
  command = plan

  assert {
    condition = length([
      for s in jsondecode(aws_iam_policy.workload_boundary["nonprod"].policy).Statement : s
      if s.Sid == "TestingBackstop" && s.Effect == "Allow" && length(setsubtract(s.Action, ["rds:StopDBInstance", "ecs:UpdateService"])) == 0
    ]) == 1
    error_message = "The nonprod boundary allows the backstop's stop and scale-in, and nothing more in that statement."
  }

  assert {
    condition     = length([for s in jsondecode(aws_iam_policy.workload_boundary["prod"].policy).Statement : s if s.Sid == "TestingBackstop"]) == 0
    error_message = "Prod has no Testing backstop."
  }
}

# Phase 6 narrowing (R9, R11, R12): no data reads by name, Cloud Map request tags admit only a new
# service, and service-linked roles only for the stack's services.
run "phase6_residual_narrowing" {
  command = plan

  assert {
    condition = length([
      for s in data.aws_iam_policy_document.deployer_session["nonprod"].statement : s.sid
      if s.effect != "Deny" && contains(s.actions, "servicediscovery:CreateService") && contains(s.resources, "*")
      && length([for c in s.condition : c if startswith(c.variable, "aws:RequestTag/")]) > 0
    ]) == 0
    error_message = "R11: request tags never admit a session CreateService on a namespace."
  }

  assert {
    condition = length([
      for s in data.aws_iam_policy_document.deployer_allow["nonprod"].statement : s.sid
      if s.sid == "NoLogOrDatabaseData" && s.effect == "Deny" && contains(s.resources, "*")
      && length(setsubtract(["logs:GetLogEvents", "logs:FilterLogEvents", "logs:StartQuery", "logs:CreateExportTask", "logs:PutSubscriptionFilter", "rds:DownloadDBLogFilePortion", "ecs:ExecuteCommand"], s.actions)) == 0
      ]) == 1 && length([
      for s in data.aws_iam_policy_document.deployer_allow["prod"].statement : s.sid
      if s.sid == "NoLogOrDatabaseData" && s.effect == "Deny" && contains(s.resources, "*")
      && length(setsubtract(["logs:GetLogEvents", "logs:FilterLogEvents", "logs:StartQuery", "logs:CreateExportTask", "logs:PutSubscriptionFilter", "rds:DownloadDBLogFilePortion", "ecs:ExecuteCommand"], s.actions)) == 0
    ]) == 1
    error_message = "R9: no deployer reads log data or database log files, exports logs or opens ECS Exec."
  }

  assert {
    condition = toset(flatten([
      for s in concat(data.aws_iam_policy_document.deployer_allow["nonprod"].statement, data.aws_iam_policy_document.deployer_allow["prod"].statement) :
      s.resources if contains(s.actions, "iam:CreateServiceLinkedRole")
      ])) == toset([
      "arn:aws:iam::229251310592:role/aws-service-role/ecs.amazonaws.com/*",
      "arn:aws:iam::229251310592:role/aws-service-role/elasticloadbalancing.amazonaws.com/*",
      "arn:aws:iam::229251310592:role/aws-service-role/rds.amazonaws.com/*",
    ])
    error_message = "R12: service-linked roles only for ECS, Elastic Load Balancing and RDS."
  }

  assert {
    condition = length([
      for s in data.aws_iam_policy_document.deployer_allow["nonprod"].statement : s.sid
      if s.effect == "Deny" && (s.sid == "NeverExportCertificates" && contains(s.actions, "acm:ExportCertificate") || s.sid == "NoExportableCertificates" && contains(s.actions, "acm:RequestCertificate"))
      ]) == 2 && length([
      for s in data.aws_iam_policy_document.deployer_allow["prod"].statement : s.sid
      if s.effect == "Deny" && (s.sid == "NeverExportCertificates" && contains(s.actions, "acm:ExportCertificate") || s.sid == "NoExportableCertificates" && contains(s.actions, "acm:RequestCertificate"))
    ]) == 2
    error_message = "R13: no deployer requests an exportable certificate or exports one."
  }
}

# Phase 6 (R7): no boundary-bound role is usable from a session that carries a source identity
# (every deployer session does), so the deployer cannot assume a role it created.
run "r7_boundary_refuses_chained_deployer_sessions" {
  command = plan

  assert {
    condition = length([
      for s in jsondecode(aws_iam_policy.workload_boundary["nonprod"].policy).Statement : s.Sid
      if s.Sid == "NeverFromADeployerSession" && s.Effect == "Deny" && s.Action == "*" && s.Resource == "*"
      && try(s.Condition.Null["aws:SourceIdentity"], "") == "false"
      ]) == 1 && length([
      for s in jsondecode(aws_iam_policy.workload_boundary["prod"].policy).Statement : s.Sid
      if s.Sid == "NeverFromADeployerSession" && s.Effect == "Deny" && s.Action == "*" && s.Resource == "*"
      && try(s.Condition.Null["aws:SourceIdentity"], "") == "false"
    ]) == 1
    error_message = "R7: each workload boundary refuses every session that carries a source identity."
  }
}

# Stage E blocker BE-2: Testing's independent session cleanup (stack/session-cleanup.tf). It widens
# only the nonprod boundary and adds one nonprod deployer policy with nonprod names, and the session
# deployer only reads. R-8 (18 Nov 2026): on by default, because D-B2 and D-B2R applied it with
# -var testing_session_cleanup=true; a root plan that omits the flag must keep every statement.
run "r8_session_cleanup_is_on_without_the_var" {
  command = plan

  assert {
    condition     = var.testing_session_cleanup == true
    error_message = "R-8: the flag defaults to true, so a plan without -var keeps the applied cleanup IAM."
  }
  assert {
    condition = toset([for s in jsondecode(aws_iam_policy.workload_boundary["nonprod"].policy).Statement : s.Sid if startswith(s.Sid, "TestingSessionCleanup")]) == toset([
      "TestingSessionCleanup", "TestingSessionCleanupLookups",
    ])
    error_message = "R-8: without -var, the nonprod boundary keeps the D-B2 TestingSessionCleanup statements."
  }
  assert {
    condition     = length(aws_iam_policy.deployer_session_cleanup) == 1 && length(aws_iam_role_policy_attachment.deployer_session_cleanup) == 1 && aws_iam_role_policy_attachment.deployer_session_cleanup[0].role == "munaxa-shared-deployer-nonprod"
    error_message = "R-8: without -var, deployer_session_cleanup exists and is attached to the nonprod deployer only."
  }
  assert {
    condition = length([for s in data.aws_iam_policy_document.deployer_session_read["nonprod"].statement : s if s.sid == "RefreshSessionCleanup" && toset(s.actions) == toset([
      "states:DescribeStateMachine", "states:ListStateMachineVersions", "states:ListTagsForResource",
      "sns:GetTopicAttributes", "sns:ListTagsForResource", "cloudwatch:ListTagsForResource",
    ])]) == 1
    error_message = "R-8: without -var, the session deployer keeps RefreshSessionCleanup with the D-B2R read set."
  }
  assert {
    condition = (
      length([for s in jsondecode(aws_iam_policy.workload_boundary["prod"].policy).Statement : s if startswith(s.Sid, "TestingSessionCleanup")]) == 0 &&
      !contains(keys(data.aws_iam_policy_document.deployer_session_read), "prod") &&
      alltrue(flatten([for s in data.aws_iam_policy_document.deployer_session_cleanup[0].statement : [for r in s.resources : r == "*" || strcontains(r, "munaxa-nonprod")]])) &&
      alltrue([for a in aws_iam_role_policy_attachment.deployer_session_cleanup : a.role != "munaxa-shared-deployer-prod"])
    )
    error_message = "R-8: the default changes nothing for prod."
  }
}

# Equality with an explicit true: the owner scripts pass -var testing_session_cleanup=true, and that
# plan must be identical to the plan without the var (no change either way).
run "r8_explicit_true_matches_the_default" {
  command = plan

  variables {
    testing_session_cleanup = true
  }

  assert {
    condition = (
      toset([for s in jsondecode(aws_iam_policy.workload_boundary["nonprod"].policy).Statement : s.Sid if startswith(s.Sid, "TestingSessionCleanup")]) == toset(["TestingSessionCleanup", "TestingSessionCleanupLookups"]) &&
      length(aws_iam_policy.deployer_session_cleanup) == 1 &&
      length([for s in data.aws_iam_policy_document.deployer_session_read["nonprod"].statement : s if s.sid == "RefreshSessionCleanup"]) == 1
    )
    error_message = "R-8: -var testing_session_cleanup=true gives the same IAM as the default."
  }
}

# Retiring the cleanup stays possible, only by an explicit false in a reviewed plan.
run "be2_session_cleanup_is_off_only_when_false" {
  command = plan

  variables {
    testing_session_cleanup = false
  }

  assert {
    condition = (
      length([for s in jsondecode(aws_iam_policy.workload_boundary["nonprod"].policy).Statement : s if startswith(s.Sid, "TestingSessionCleanup")]) == 0 &&
      length(aws_iam_policy.deployer_session_cleanup) == 0 && length(aws_iam_role_policy_attachment.deployer_session_cleanup) == 0 &&
      length([for s in data.aws_iam_policy_document.deployer_session_read["nonprod"].statement : s if s.sid == "RefreshSessionCleanup"]) == 0
    )
    error_message = "With testing_session_cleanup = false, none of the cleanup IAM exists."
  }
}

run "be2_session_cleanup_widens_only_nonprod" {
  command = plan

  variables {
    testing_session_cleanup = true
  }

  assert {
    condition     = length([for s in jsondecode(aws_iam_policy.workload_boundary["prod"].policy).Statement : s if startswith(s.Sid, "TestingSessionCleanup")]) == 0
    error_message = "The prod boundary never admits the Testing cleanup."
  }
  assert {
    condition = alltrue(flatten([for s in jsondecode(aws_iam_policy.workload_boundary["nonprod"].policy).Statement : [
      for r in s.Resource : r == "*" || strcontains(r, "munaxa-nonprod")
    ] if startswith(s.Sid, "TestingSessionCleanup")]))
    error_message = "The nonprod boundary admits the cleanup on nonprod names only (lookups on *)."
  }
  assert {
    condition = alltrue([for s in jsondecode(aws_iam_policy.workload_boundary["nonprod"].policy).Statement :
      length(setsubtract(s.Action, ["elasticloadbalancing:DescribeLoadBalancers", "ecs:ListTasks", "secretsmanager:ListSecrets"])) == 0
    if s.Sid == "TestingSessionCleanupLookups"])
    error_message = "Only the three lookups are on *."
  }
  assert {
    condition = alltrue([for s in jsondecode(aws_iam_policy.workload_boundary["nonprod"].policy).Statement :
      !contains(s.Action, "secretsmanager:GetSecretValue") && !contains(s.Action, "secretsmanager:PutSecretValue")
    if startswith(s.Sid, "TestingSessionCleanup")])
    error_message = "The cleanup statements never add a secret value action."
  }
  assert {
    condition     = length(aws_iam_policy.deployer_session_cleanup) == 1 && aws_iam_role_policy_attachment.deployer_session_cleanup[0].role == "munaxa-shared-deployer-nonprod"
    error_message = "One cleanup policy, attached to the nonprod deployer only."
  }
  assert {
    condition = alltrue([for s in data.aws_iam_policy_document.deployer_session_cleanup[0].statement :
      alltrue([for r in s.resources : r == "*" || strcontains(r, "munaxa-nonprod")])
    ])
    error_message = "The deployer's cleanup policy names nonprod resources only."
  }
  assert {
    condition = alltrue([for s in data.aws_iam_policy_document.deployer_session_cleanup[0].statement :
      !contains(s.resources, "*") || toset(s.actions) == toset(["states:ValidateStateMachineDefinition"])
    ])
    error_message = "Only definition validation is on *."
  }
  assert {
    condition = anytrue([for s in data.aws_iam_policy_document.deployer_session_cleanup[0].statement :
      s.sid == "PassTheCleanupRole" && toset(one(s.condition).values) == toset(["states.amazonaws.com"]) && toset(s.resources) == toset(["arn:aws:iam::229251310592:role/munaxa-shared/munaxa-nonprod-session-cleanup"])
    ])
    error_message = "The deployer passes only the cleanup role, only to Step Functions."
  }
  assert {
    condition = alltrue([for s in data.aws_iam_policy_document.deployer_session_read["nonprod"].statement :
      alltrue([for a in s.actions : can(regex(":(Describe|List|Get)", a))])
    if s.sid == "RefreshSessionCleanup"]) && length([for s in data.aws_iam_policy_document.deployer_session_read["nonprod"].statement : s if s.sid == "RefreshSessionCleanup"]) == 1
    error_message = "The session deployer gains reads only, so session plans still refresh after the cleanup is applied."
  }
  # Scheduled down run 44274042137 (18 Nov 2026) failed at refresh: the provider's state machine read
  # also calls ListStateMachineVersions. Every refresh read of the applied cleanup resources must be
  # here (or in deployer_read: scheduler:GetSchedule, cloudwatch:DescribeAlarms), and no write.
  assert {
    condition = alltrue([for s in data.aws_iam_policy_document.deployer_session_read["nonprod"].statement :
      length(setsubtract([
        "states:DescribeStateMachine", "states:ListStateMachineVersions", "states:ListTagsForResource",
        "sns:GetTopicAttributes", "sns:ListTagsForResource", "cloudwatch:ListTagsForResource",
      ], s.actions)) == 0 &&
      !contains(s.actions, "states:ValidateStateMachineDefinition") &&
      alltrue([for r in s.resources : strcontains(r, ":munaxa-nonprod-")])
    if s.sid == "RefreshSessionCleanup"])
    error_message = "The session deployer refreshes the cleanup state machine (incl. its versions), topic and alarms, on nonprod names only, and never validates a definition."
  }
}

# H-20 enforced (scripts/aws/session-cleanup-gate.sh, before every `up` in aws-session.yml): the
# session deployer gains two reads on the cleanup state machine's executions, nonprod only, and no
# write. Its other reads come from deployer_read, which is attached to the session role.
run "h20_gate_reads_only_the_cleanup_executions" {
  command = plan

  variables {
    testing_session_cleanup = true
  }

  assert {
    condition = length([for s in data.aws_iam_policy_document.deployer_session_read["nonprod"].statement : s if s.sid == "GateSessionCleanup"
      && toset(s.actions) == toset(["states:ListExecutions", "states:DescribeExecution"])
      && toset(s.resources) == toset([
        "arn:aws:states:eu-central-1:229251310592:stateMachine:munaxa-nonprod-session-cleanup",
        "arn:aws:states:eu-central-1:229251310592:execution:munaxa-nonprod-session-cleanup:*",
      ])
    ]) == 1
    error_message = "H-20: one GateSessionCleanup statement, ListExecutions and DescribeExecution on the cleanup state machine and its executions only."
  }
  assert {
    condition = alltrue([for a in ["scheduler:GetSchedule", "scheduler:ListSchedules", "cloudwatch:DescribeAlarms"] :
      anytrue([for s in data.aws_iam_policy_document.deployer_read.statement : contains(s.actions, a) && contains(s.resources, "*")])
    ]) && aws_iam_role_policy_attachment.deployer_session_read["nonprod"].role == aws_iam_role.deployer_session["nonprod"].name
    error_message = "H-20: the gate's schedule and alarm reads come from deployer_read, attached to the session role."
  }
  assert {
    condition = alltrue(flatten([for s in data.aws_iam_policy_document.deployer_session_read["nonprod"].statement : [
      for a in s.actions : !contains(["scheduler:GetSchedule", "scheduler:ListSchedules", "cloudwatch:DescribeAlarms"], a)
    ]]))
    error_message = "H-20: no duplicate of a deployer_read action in the session read policy."
  }
  assert {
    condition = alltrue(flatten([for s in data.aws_iam_policy_document.deployer_session_read["nonprod"].statement : [
      for a in s.actions : can(regex("^[a-z0-9-]+:(Describe|List|Get)[A-Za-z*]*$", a))
    ]]))
    error_message = "H-20: the session read policy holds Describe/List/Get actions only (no Start, Stop or other write)."
  }
  assert {
    condition = alltrue(flatten([for s in data.aws_iam_policy_document.deployer_session["nonprod"].statement : [
      for a in s.actions : !can(regex("^(states:|\\*$)", a))
    ] if s.effect != "Deny"]))
    error_message = "H-20: the session deployer's own policy allows no Step Functions action (no StartExecution, StopExecution or any write)."
  }
}

# The policy cannot widen to prod: a prod session deployer is refused by the variable's own validation,
# and the nonprod session read policy names no prod resource.
run "h20_gate_reads_never_reach_prod" {
  command = plan

  variables {
    testing_session_cleanup = true
    session_environments = {
      nonprod = ["aws-nonprod-session"]
      prod    = ["aws-prod-session"]
    }
  }

  expect_failures = [var.session_environments]
}

run "h20_nonprod_session_reads_name_no_prod_resource" {
  command = plan

  variables {
    testing_session_cleanup = true
  }

  assert {
    condition = alltrue(flatten([for s in data.aws_iam_policy_document.deployer_session_read["nonprod"].statement : [
      for r in s.resources : !strcontains(r, "munaxa-prod")
    ]])) && !contains(keys(data.aws_iam_policy_document.deployer_session_read), "prod")
    error_message = "H-20: the session read policy exists for nonprod only and names no prod resource."
  }
}

run "h20_gate_reads_are_off_with_the_cleanup" {
  command = plan

  variables {
    testing_session_cleanup = false
  }

  assert {
    condition     = length([for s in data.aws_iam_policy_document.deployer_session_read["nonprod"].statement : s if s.sid == "GateSessionCleanup"]) == 0
    error_message = "H-20: without the cleanup there is nothing to gate on, so no execution reads."
  }
}

# Testing's RDS restart stop (stack/rds-restart-stop.tf, iam_rds_restart_stop.tf): OFF by default,
# so merging changes no bootstrap plan. On, it adds exactly four nonprod boundary statements, one
# nonprod deployer policy (the one EventBridge rule and passing the two roles) and one session read
# statement, and needs the session cleanup.
run "rds_restart_stop_is_off_by_default" {
  command = plan

  assert {
    condition     = var.testing_rds_restart_stop == false
    error_message = "The restart stop bootstrap flag defaults to false."
  }
  assert {
    condition = (
      length([for s in jsondecode(aws_iam_policy.workload_boundary["nonprod"].policy).Statement : s if startswith(s.Sid, "TestingRdsRestartStop")]) == 0 &&
      length([for s in jsondecode(aws_iam_policy.workload_boundary["prod"].policy).Statement : s if startswith(s.Sid, "TestingRdsRestartStop")]) == 0
    )
    error_message = "Off: no boundary gains a restart stop statement."
  }
  # The applied nonprod boundary (D-B2, D-B2R, and v5 of 29 Nov 2026 with the two Control delivery
  # statements): exactly these statements, in this order, so the default plan is unchanged.
  assert {
    condition = [for s in jsondecode(aws_iam_policy.workload_boundary["nonprod"].policy).Statement : s.Sid] == [
      "EcrSignIn", "EcrPull", "Logs", "OwnSecrets", "OwnRdsMasterSecret", "OwnRdsMasterSecretByTag", "OwnKeys",
      "OwnFileBuckets", "ScheduledTasks", "PassOwnRoles", "ThisRegionOnly", "NeverFromADeployerSession",
      "NeverTheOtherEnvironment", "NeverMunaxaDocsProduction", "MunaxaDocsImagesPullOnly", "TestingBackstop",
      "SchoolBusRoutes", "ControlTokenDelivery", "ControlTokenDeliveryEncrypt", "TestingSessionCleanup",
      "TestingSessionCleanupLookups",
    ]
    error_message = "Off: the nonprod boundary keeps exactly the applied statements, in order."
  }
  # School bus routes (28 Dec 2026): only the two Amazon route actions, only on the default
  # provider in this region, and only in the nonprod boundary.
  assert {
    condition = length([for s in jsondecode(aws_iam_policy.workload_boundary["nonprod"].policy).Statement : s
      if s.Sid == "SchoolBusRoutes" && s.Effect == "Allow" &&
      toset(s.Action) == toset(["geo-routes:CalculateRoutes", "geo-routes:OptimizeWaypoints"]) &&
    s.Resource == ["arn:aws:geo-routes:eu-central-1::provider/default"]]) == 1
    error_message = "The nonprod boundary allows exactly the two School route actions on the default provider."
  }
  assert {
    condition     = length([for s in jsondecode(aws_iam_policy.workload_boundary["prod"].policy).Statement : s if s.Sid == "SchoolBusRoutes"]) == 0
    error_message = "The prod boundary gains no School route statement yet."
  }
  assert {
    condition = (
      length(data.aws_iam_policy_document.deployer_rds_restart_stop) == 0 &&
      length(aws_iam_policy.deployer_rds_restart_stop) == 0 &&
      length(aws_iam_role_policy_attachment.deployer_rds_restart_stop) == 0
    )
    error_message = "Off: no restart stop deployer policy or attachment."
  }
  assert {
    condition = [for s in data.aws_iam_policy_document.deployer_session_read["nonprod"].statement : s.sid] == [
      "RefreshOwnKeys", "RefreshOwnSecretContainers", "RefreshOwnBuckets", "RefreshOwnRoles", "RefreshSessionCleanup", "GateSessionCleanup",
    ]
    error_message = "Off: the session read policy keeps exactly the applied statements, with no events read."
  }
}

run "rds_restart_stop_needs_the_session_cleanup" {
  command = plan

  variables {
    testing_rds_restart_stop = true
    testing_session_cleanup  = false
  }

  expect_failures = [var.testing_rds_restart_stop]
}

run "rds_restart_stop_on_adds_exactly_these_statements" {
  command = plan

  variables {
    testing_rds_restart_stop = true
  }

  assert {
    condition = [for s in jsondecode(aws_iam_policy.workload_boundary["nonprod"].policy).Statement : s if startswith(s.Sid, "TestingRdsRestartStop")] == [
      {
        Sid      = "TestingRdsRestartStop"
        Effect   = "Allow"
        Action   = ["states:StartExecution"]
        Resource = ["arn:aws:states:eu-central-1:229251310592:stateMachine:munaxa-nonprod-rds-restart-stop"]
      },
      {
        Sid      = "TestingRdsRestartStopLookups"
        Effect   = "Allow"
        Action   = ["scheduler:ListSchedules"]
        Resource = ["*"]
      },
      {
        Sid       = "TestingRdsRestartStopRotationMetadata"
        Effect    = "Allow"
        Action    = ["secretsmanager:DescribeSecret"]
        Resource  = ["arn:aws:secretsmanager:eu-central-1:229251310592:secret:rds!*"]
        Condition = { StringEquals = { "aws:ResourceTag/aws:rds:primaryDBInstanceArn" = "arn:aws:rds:eu-central-1:229251310592:db:munaxa-nonprod-pg" } }
      },
      {
        Sid       = "TestingRdsRestartStopRotationMetadataByTag"
        Effect    = "Allow"
        Action    = ["secretsmanager:DescribeSecret"]
        Resource  = ["arn:aws:secretsmanager:eu-central-1:229251310592:secret:rds!*"]
        Condition = { StringEquals = { "aws:ResourceTag/Project" = "munaxa", "aws:ResourceTag/Environment" = "nonprod" } }
      },
    ]
    error_message = "On: the nonprod boundary gains exactly StartExecution on this state machine, ListSchedules, and DescribeSecret on the nonprod master secret."
  }
  assert {
    condition     = length(jsondecode(aws_iam_policy.workload_boundary["nonprod"].policy).Statement) == 25
    error_message = "On: the nonprod boundary has the 21 applied statements plus 4, nothing else changed."
  }
  assert {
    condition = [for s in jsondecode(aws_iam_policy.workload_boundary["prod"].policy).Statement : s.Sid] == [
      "EcrSignIn", "EcrPull", "Logs", "OwnSecrets", "OwnRdsMasterSecret", "OwnRdsMasterSecretByTag", "OwnKeys",
      "OwnFileBuckets", "ScheduledTasks", "PassOwnRoles", "ThisRegionOnly", "NeverFromADeployerSession",
      "NeverTheOtherEnvironment", "NeverMunaxaDocsProduction", "MunaxaDocsImagesPullOnly",
    ]
    error_message = "On: the prod boundary is unchanged."
  }
  assert {
    condition = alltrue(flatten([for s in jsondecode(aws_iam_policy.workload_boundary["nonprod"].policy).Statement : [
      for a in s.Action : !contains(["secretsmanager:GetSecretValue", "secretsmanager:BatchGetSecretValue", "secretsmanager:PutSecretValue", "rds:StartDBInstance"], a)
    ] if startswith(s.Sid, "TestingRdsRestartStop")]))
    error_message = "On: no secret value action and no database start."
  }

  assert {
    condition = (
      length(aws_iam_policy.deployer_rds_restart_stop) == 1 &&
      aws_iam_policy.deployer_rds_restart_stop[0].name == "munaxa-shared-deployer-nonprod-rds-restart-stop" &&
      aws_iam_policy.deployer_rds_restart_stop[0].path == "/munaxa-shared/bootstrap/" &&
      length(aws_iam_role_policy_attachment.deployer_rds_restart_stop) == 1 &&
      aws_iam_role_policy_attachment.deployer_rds_restart_stop[0].role == "munaxa-shared-deployer-nonprod"
    )
    error_message = "On: one restart stop policy, attached to the nonprod deployer only."
  }
  assert {
    condition = [for s in data.aws_iam_policy_document.deployer_rds_restart_stop[0].statement : {
      sid = s.sid, actions = toset(s.actions), resources = toset(s.resources), passed = toset(flatten([for c in s.condition : c.values if c.variable == "iam:PassedToService"]))
      }] == [
      {
        sid = "OwnRestartStopRule"
        actions = toset([
          "events:PutRule", "events:DeleteRule", "events:DescribeRule", "events:PutTargets", "events:RemoveTargets",
          "events:ListTargetsByRule", "events:TagResource", "events:UntagResource", "events:ListTagsForResource",
        ])
        resources = toset(["arn:aws:events:eu-central-1:229251310592:rule/munaxa-nonprod-rds-restart-stop"])
        passed    = toset([])
      },
      {
        sid       = "PassTheRestartStopRole"
        actions   = toset(["iam:PassRole"])
        resources = toset(["arn:aws:iam::229251310592:role/munaxa-shared/munaxa-nonprod-rds-restart-stop"])
        passed    = toset(["states.amazonaws.com"])
      },
      {
        sid       = "PassTheRestartStopEventsRole"
        actions   = toset(["iam:PassRole"])
        resources = toset(["arn:aws:iam::229251310592:role/munaxa-shared/munaxa-nonprod-rds-restart-stop-events"])
        passed    = toset(["events.amazonaws.com"])
      },
    ]
    error_message = "On: the deployer gains events on the one rule and passes each of the two roles to its one service, nothing else."
  }

  assert {
    condition = length([for s in data.aws_iam_policy_document.deployer_session_read["nonprod"].statement : s if s.sid == "RefreshRdsRestartStop"
      && toset(s.actions) == toset(["events:DescribeRule", "events:ListTargetsByRule", "events:ListTagsForResource"])
      && toset(s.resources) == toset(["arn:aws:events:eu-central-1:229251310592:rule/munaxa-nonprod-rds-restart-stop"])
    ]) == 1
    error_message = "On: the session deployer gains the three events reads a refresh makes, on the one rule."
  }
  assert {
    condition = [for s in data.aws_iam_policy_document.deployer_session_read["nonprod"].statement : s.sid] == [
      "RefreshOwnKeys", "RefreshOwnSecretContainers", "RefreshOwnBuckets", "RefreshOwnRoles", "RefreshSessionCleanup", "GateSessionCleanup", "RefreshRdsRestartStop",
    ]
    error_message = "On: the session read policy gains only RefreshRdsRestartStop."
  }
  # Unchanged by the flag: the session cleanup IAM and the deployer's own policies.
  assert {
    condition = (
      length(aws_iam_policy.deployer_session_cleanup) == 1 &&
      length([for s in data.aws_iam_policy_document.deployer_session_cleanup[0].statement : s]) == 4 &&
      length(data.aws_iam_policy_document.deployer_session["nonprod"].statement) == length([for s in data.aws_iam_policy_document.deployer_session["nonprod"].statement : s if !can(regex("^events:", join(",", s.actions)))])
    )
    error_message = "On: the cleanup policy and the session deployer's own policy are unchanged; no events write for sessions."
  }
}

# Testing images without a reviewer (publish-images-testing.yml): each product publisher gains one
# statement for its own image-testing environment, only on main and only for that file. The
# release statement (image-release, image/* tags) is unchanged.
run "testing_image_publishing_is_main_only_and_one_file" {
  command = plan

  assert {
    condition = alltrue([
      for repo in keys(var.image_repositories) : length(data.aws_iam_policy_document.publisher_trust[repo].statement) == 2
    ])
    error_message = "Each publisher trusts exactly two statements: the release path and the Testing path."
  }

  assert {
    condition = alltrue([
      for repo in keys(var.image_repositories) : toset(flatten([
        for s in data.aws_iam_policy_document.publisher_trust[repo].statement : [
          for c in s.condition : c.values if c.variable == "token.actions.githubusercontent.com:sub"
        ]
      ])) == toset(["${local.subject[repo]}:environment:image-release", "${local.subject[repo]}:environment:image-testing"])
    ])
    error_message = "A publisher trusts only its own repository's image-release and image-testing environments."
  }

  assert {
    condition = alltrue([
      for repo in keys(var.image_repositories) : anytrue([
        for s in data.aws_iam_policy_document.publisher_trust[repo].statement :
        contains(flatten([for c in s.condition : c.values if c.variable == "token.actions.githubusercontent.com:sub"]), "${local.subject[repo]}:environment:image-testing")
        && flatten([for c in s.condition : c.values if c.variable == "token.actions.githubusercontent.com:ref" && c.test == "StringEquals"]) == ["refs/heads/main"]
        && flatten([for c in s.condition : c.values if c.variable == "token.actions.githubusercontent.com:job_workflow_ref" && c.test == "StringEquals"]) == ["munaxa/${repo}/.github/workflows/publish-images-testing.yml@refs/heads/main"]
        && length([for c in s.condition : c if c.test != "StringEquals"]) == 0
      ])
    ])
    error_message = "The image-testing statement requires refs/heads/main and publish-images-testing.yml exactly, with no wildcard."
  }

  assert {
    condition = alltrue([
      for repo in keys(var.image_repositories) : anytrue([
        for s in data.aws_iam_policy_document.publisher_trust[repo].statement :
        contains(flatten([for c in s.condition : c.values if c.variable == "token.actions.githubusercontent.com:sub"]), "${local.subject[repo]}:environment:image-release")
        && flatten([for c in s.condition : c.values if c.variable == "token.actions.githubusercontent.com:ref"]) == ["refs/tags/image/*"]
      ])
    ])
    error_message = "The release statement is unchanged: image-release on image/* tags."
  }

  assert {
    condition = alltrue([
      for k, p in aws_ecr_lifecycle_policy.image : (
        jsondecode(p.policy).rules[1].selection.tagPatternList == ["testing-*"]
        && jsondecode(p.policy).rules[1].selection.countNumber == 30
        && jsondecode(p.policy).rules[2].selection.tagPatternList == ["sha-*"]
        && jsondecode(p.policy).rules[2].selection.countNumber == 20
        && length([for r in jsondecode(p.policy).rules : r if r.selection.tagStatus == "any"]) == 0
      )
    ])
    error_message = "Testing builds (testing-*) are kept apart from release images (sha-*), and no rule counts both."
  }
}

run "testing_image_environment_cannot_be_image_release" {
  command = plan

  variables {
    testing_image_environment = "image-release"
  }

  expect_failures = [var.testing_image_environment]
}

# Licence credentials delivered by Control (stack/control-credential-delivery.tf, report
# 2026-11-29-control-credential-delivery): with testing_control_credential_delivery, the nonprod boundary admits adding a version to a
# -control-token secret of its own environment and the matching data-key request through Secrets
# Manager, nothing more; prod is unchanged until its first delivery.
run "control_token_delivery_can_be_retired" {
  command = plan

  variables {
    testing_control_credential_delivery = false
  }

  assert {
    condition = alltrue([
      for env in ["nonprod", "prod"] : length([
        for s in jsondecode(aws_iam_policy.workload_boundary[env].policy).Statement : s if startswith(s.Sid, "ControlTokenDelivery")
      ]) == 0
    ])
    error_message = "Off: no boundary has a delivery statement."
  }
}

# On by default since it was applied (v5 of the nonprod boundary, 29 Nov 2026).
run "control_token_delivery_is_write_only_and_nonprod_only" {
  command = plan

  assert {
    condition = length([
      for s in jsondecode(aws_iam_policy.workload_boundary["nonprod"].policy).Statement : s
      if s.Sid == "ControlTokenDelivery" && s.Effect == "Allow" && s.Action == "secretsmanager:PutSecretValue"
      && s.Resource == "arn:aws:secretsmanager:eu-central-1:229251310592:secret:munaxa-nonprod/*-control-token-??????"
      ]) == 1 && length([
      for s in jsondecode(aws_iam_policy.workload_boundary["nonprod"].policy).Statement : s
      if s.Sid == "ControlTokenDeliveryEncrypt" && s.Effect == "Allow" && s.Action == "kms:GenerateDataKey"
      && s.Condition.StringEquals == { "aws:ResourceTag/Project" = "munaxa", "aws:ResourceTag/Environment" = "nonprod", "kms:ViaService" = "secretsmanager.eu-central-1.amazonaws.com" }
    ]) == 1
    error_message = "The nonprod boundary admits PutSecretValue on its own -control-token secrets and GenerateDataKey through Secrets Manager on its own keys only."
  }

  assert {
    condition = length([
      for s in jsondecode(aws_iam_policy.workload_boundary["nonprod"].policy).Statement : s
      if s.Effect == "Allow" && strcontains(jsonencode(s.Action), "PutSecretValue") && s.Sid != "ControlTokenDelivery"
      ]) == 0 && length([
      for s in jsondecode(aws_iam_policy.workload_boundary["prod"].policy).Statement : s
      if startswith(s.Sid, "ControlTokenDelivery")
    ]) == 0
    error_message = "No other boundary statement writes a secret, and prod has no delivery statement yet."
  }
}

# --- Munaxa's own map (maps.tf) ----------------------------------------------------------------

run "maps_can_be_retired" {
  command = plan

  variables {
    maps_enabled      = false
    maps_host_enabled = false
  }

  assert {
    condition = (
      length(aws_s3_bucket.maps) == 0 && length(aws_cloudfront_distribution.maps) == 0 &&
      length(aws_acm_certificate.maps) == 0 && length(aws_iam_role.maps_publisher) == 0 &&
      output.maps == null
    )
    error_message = "With maps_enabled = false there is no maps resource."
  }
}

run "maps_bucket_is_private_and_read_only_by_its_distribution" {
  command = plan

  variables {
    maps_host_enabled = false
  }

  assert {
    condition     = aws_s3_bucket.maps[0].bucket == "munaxa-shared-maps-229251310592"
    error_message = "The maps bucket is munaxa-shared-maps-<account> (never munaxa-<env>-*, which deployers may write)."
  }

  assert {
    condition = (
      aws_s3_bucket_public_access_block.maps[0].block_public_acls &&
      aws_s3_bucket_public_access_block.maps[0].block_public_policy &&
      aws_s3_bucket_public_access_block.maps[0].ignore_public_acls &&
      aws_s3_bucket_public_access_block.maps[0].restrict_public_buckets
    )
    error_message = "Block Public Access is fully on."
  }

  assert {
    condition = jsondecode(aws_s3_bucket_policy.maps[0].policy).Statement == [
      {
        Sid       = "TlsOnly"
        Effect    = "Deny"
        Principal = "*"
        Action    = "s3:*"
        Resource  = ["arn:aws:s3:::munaxa-shared-maps-229251310592", "arn:aws:s3:::munaxa-shared-maps-229251310592/*"]
        Condition = { Bool = { "aws:SecureTransport" = "false" } }
      },
      {
        Sid       = "ThisDistributionReads"
        Effect    = "Allow"
        Principal = { Service = "cloudfront.amazonaws.com" }
        Action    = "s3:GetObject"
        Resource  = "arn:aws:s3:::munaxa-shared-maps-229251310592/*"
        Condition = { StringEquals = { "AWS:SourceArn" = "arn:aws:cloudfront::229251310592:distribution/EMAPS0000000" } }
      },
    ]
    error_message = "Only this distribution reads (GetObject), and only over TLS; no public read, no list."
  }

  assert {
    condition = (
      aws_cloudfront_origin_access_control.maps[0].signing_behavior == "always" &&
      aws_cloudfront_origin_access_control.maps[0].signing_protocol == "sigv4"
    )
    error_message = "CloudFront signs every origin request (origin access control)."
  }

  assert {
    condition = (
      aws_cloudfront_distribution.maps[0].default_cache_behavior[0].viewer_protocol_policy == "https-only" &&
      toset(aws_cloudfront_distribution.maps[0].default_cache_behavior[0].allowed_methods) == toset(["GET", "HEAD", "OPTIONS"]) &&
      length(aws_cloudfront_distribution.maps[0].logging_config) == 0 &&
      length(aws_cloudfront_distribution.maps[0].aliases) == 0 &&
      aws_cloudfront_distribution.maps[0].viewer_certificate[0].cloudfront_default_certificate
    )
    error_message = "HTTPS only, read methods only, no access logs; no alias until maps_host_enabled."
  }

  assert {
    condition = (
      toset(aws_cloudfront_response_headers_policy.maps[0].cors_config[0].access_control_allow_origins[0].items) == toset(var.maps_allowed_origins) &&
      !aws_cloudfront_response_headers_policy.maps[0].cors_config[0].access_control_allow_credentials &&
      alltrue([for r in aws_s3_bucket_cors_configuration.maps[0].cors_rule : toset(r.allowed_origins) == toset(var.maps_allowed_origins)])
    )
    error_message = "CORS admits the Munaxa app origins only, without credentials."
  }

  assert {
    condition = (
      aws_budgets_budget.maps[0].limit_amount == "10" &&
      jsonencode([for f in aws_budgets_budget.maps[0].cost_filter : f.values]) == jsonencode([["Amazon CloudFront"]])
    )
    error_message = "CloudFront has its own US$10 budget (cost backstop, review M1)."
  }

  assert {
    condition     = aws_acm_certificate.maps[0].domain_name == "maps.munaxa.com"
    error_message = "The certificate is for maps.munaxa.com."
  }
}

run "maps_publisher_is_main_only_one_workflow_and_this_bucket_only" {
  command = plan

  variables {
    maps_enabled = true
  }

  assert {
    condition = jsonencode({
      for c in data.aws_iam_policy_document.maps_publisher_trust[0].statement[0].condition : c.variable => c.values
      }) == jsonencode({
      "token.actions.githubusercontent.com:aud"              = ["sts.amazonaws.com"]
      "token.actions.githubusercontent.com:sub"              = ["repo:munaxa@311481412/munaxa-platform@1318353961:environment:maps-publish"]
      "token.actions.githubusercontent.com:ref"              = ["refs/heads/main"]
      "token.actions.githubusercontent.com:job_workflow_ref" = ["munaxa/munaxa-platform/.github/workflows/maps-refresh.yml@refs/heads/main"]
    })
    error_message = "Only munaxa-platform's maps-refresh.yml, on main, in the maps-publish environment."
  }

  assert {
    condition     = length(data.aws_iam_policy_document.maps_publisher_trust[0].statement) == 1
    error_message = "One trust statement."
  }

  assert {
    condition = jsondecode(aws_iam_role_policy.maps_publisher[0].policy).Statement == [
      { Sid = "List", Effect = "Allow", Action = "s3:ListBucket", Resource = "arn:aws:s3:::munaxa-shared-maps-229251310592" },
      {
        Sid    = "Write"
        Effect = "Allow"
        Action = "s3:PutObject"
        Resource = [
          "arn:aws:s3:::munaxa-shared-maps-229251310592/tiles/*",
          "arn:aws:s3:::munaxa-shared-maps-229251310592/assets/*",
          "arn:aws:s3:::munaxa-shared-maps-229251310592/styles/*",
        ]
      },
      { Sid = "RemoveOldTiles", Effect = "Allow", Action = "s3:DeleteObject", Resource = "arn:aws:s3:::munaxa-shared-maps-229251310592/tiles/*" },
    ]
    error_message = "The publisher writes the three map prefixes of this one bucket, removes only map files, reads nothing (no CloudFront, no IAM)."
  }

  assert {
    condition     = aws_iam_role.maps_publisher[0].path == "/munaxa-shared/bootstrap/"
    error_message = "Under /munaxa-shared/bootstrap/, which every deployer is denied (NeverMunaxaDocsOrBootstrap)."
  }
}

run "maps_are_on_and_served_on_maps_host_by_default" {
  command = plan

  assert {
    condition = (
      aws_cloudfront_distribution.maps[0].aliases == toset(["maps.munaxa.com"]) &&
      !aws_cloudfront_distribution.maps[0].viewer_certificate[0].cloudfront_default_certificate &&
      aws_cloudfront_distribution.maps[0].viewer_certificate[0].minimum_protocol_version == "TLSv1.2_2021" &&
      aws_cloudfront_distribution.maps[0].viewer_certificate[0].ssl_support_method == "sni-only"
    )
    error_message = "On maps_host: its own certificate, SNI, TLS 1.2 or later."
  }
}

run "maps_host_needs_maps" {
  command = plan

  variables {
    maps_enabled      = false
    maps_host_enabled = true
  }

  expect_failures = [var.maps_host_enabled]
}

run "maps_origins_are_exact_https_hosts" {
  command = plan

  variables {
    maps_allowed_origins = ["https://*.munaxa.com"]
  }

  expect_failures = [var.maps_allowed_origins]
}

# Testing continuous deployment (iam_testing_cd.tf; review 2026-12-03-testing-cd-security-review H-1):
# its own CI role and deployer, trusted only from aws-nonprod-cd on main for two workflow files; the
# deployer writes only task definitions, service moves, migrate tasks and passes only exact roles.
# The session deployer gains only the stable ALB record.
run "testing_cd_has_its_own_narrow_role" {
  command = plan

  assert {
    condition = length([for s in data.aws_iam_policy_document.ci_testing_cd_trust.statement : s if
      length([for c in s.condition : c if c.variable == "token.actions.githubusercontent.com:job_workflow_ref" && toset(c.values) == toset([
        "munaxa/munaxa-platform/.github/workflows/testing-deploy.yml@refs/heads/main",
        "munaxa/munaxa-platform/.github/workflows/aws-session.yml@refs/heads/main",
      ])]) == 1
      && length([for c in s.condition : c if c.variable == "token.actions.githubusercontent.com:ref" && toset(c.values) == toset(["refs/heads/main"])]) == 1
      && length([for c in s.condition : c if c.variable == "token.actions.githubusercontent.com:sub" && length(c.values) == 1 && endswith(c.values[0], ":environment:aws-nonprod-cd")]) == 1
    ]) == 1
    error_message = "H-1: the CD CI role trusts only aws-nonprod-cd, main and the two workflow files."
  }

  assert {
    condition = toset(flatten([for s in data.aws_iam_policy_document.deployer_testing_cd.statement : s.actions])) == toset([
      "ecs:RegisterTaskDefinition", "ecs:DeregisterTaskDefinition", "ecs:TagResource", "ecs:UpdateService", "ecs:RunTask", "iam:PassRole",
    ])
    error_message = "Testing CD writes task definitions, service moves and migrate tasks only."
  }

  assert {
    condition = alltrue([for s in data.aws_iam_policy_document.deployer_testing_cd.statement :
      alltrue([for r in s.resources : r == "*" || strcontains(r, "munaxa-nonprod-") || strcontains(r, "cluster/munaxa-nonprod") || strcontains(r, "service/munaxa-nonprod/")])
    ])
    error_message = "Testing CD: nonprod resources only."
  }

  assert {
    condition = alltrue([for s in data.aws_iam_policy_document.deployer_testing_cd.statement :
      length([for c in s.condition : c if c.variable == "aws:RequestTag/Environment" && toset(c.values) == toset(["nonprod"])]) == 1
      if contains(s.resources, "*")
    ])
    error_message = "Testing CD: a statement on * needs Environment = nonprod in the request tags."
  }

  assert {
    condition = alltrue([for s in data.aws_iam_policy_document.deployer_testing_cd.statement :
      toset(s.resources) == toset([for p in ["identity", "control", "docs", "work", "school"] : "arn:aws:ecs:eu-central-1:229251310592:task-definition/munaxa-nonprod-${p}-migrate:*"])
      && length([for c in s.condition : c if c.variable == "ecs:cluster" && toset(c.values) == toset(["arn:aws:ecs:eu-central-1:229251310592:cluster/munaxa-nonprod"])]) == 1
      if contains(s.actions, "ecs:RunTask")
    ])
    error_message = "Testing CD: RunTask only on the five migrate families, in the nonprod cluster."
  }

  # H-1: PassRole names exact roles, never a wildcard, and only to ECS tasks.
  assert {
    condition = alltrue([for s in data.aws_iam_policy_document.deployer_testing_cd.statement :
      alltrue([for r in s.resources : !strcontains(r, "*") && startswith(r, "arn:aws:iam::229251310592:role/munaxa-shared/munaxa-nonprod-")])
      && length([for c in s.condition : c if c.variable == "iam:PassedToService" && toset(c.values) == toset(["ecs-tasks.amazonaws.com"])]) == 1
      if contains(s.actions, "iam:PassRole")
    ])
    error_message = "H-1: PassRole only of exact nonprod task roles, to ECS tasks."
  }

  assert {
    condition = length(data.aws_iam_policy_document.deployer_testing_cd_guardrails.source_policy_documents) == 1 && length([
      for s in data.aws_iam_policy_document.deployer_testing_cd_guardrails.statement : s if s.effect == "Deny"
    ]) == 2 && length([for s in data.aws_iam_policy_document.deployer_testing_cd_guardrails.statement : s if s.effect != "Deny"]) == 0
    error_message = "Testing CD carries the nonprod deployer's guardrails and the session's denies, and its inline policy allows nothing more."
  }

  # The session deployer gains only the edge record (and its inline policy is unchanged: h3 run).
  assert {
    condition = toset(flatten([for s in data.aws_iam_policy_document.deployer_session_edge.statement : s.actions])) == toset(["route53:ChangeResourceRecordSets"]) && alltrue([
      for s in data.aws_iam_policy_document.deployer_session_edge.statement :
      length([for c in s.condition : c if c.test == "ForAllValues:StringEquals" && c.variable == "route53:ChangeResourceRecordSetsNormalizedRecordNames" && toset(c.values) == toset(["testing-edge.munaxa.com"])]) == 1
      && length([for c in s.condition : c if c.test == "ForAllValues:StringEquals" && c.variable == "route53:ChangeResourceRecordSetsRecordTypes" && toset(c.values) == toset(["A"])]) == 1
      && length([for c in s.condition : c if c.test == "Null" && toset(c.values) == toset(["false"])]) == 2
    ])
    error_message = "The session changes only the stable ALB name, type A, and never a request without those keys."
  }
}
