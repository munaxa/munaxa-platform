# Testing continuous deployment (report 2026-12-03-testing-continuous-deployment; security review
# 2026-12-03-testing-cd-security-review, finding H-1).
#
# .github/workflows/testing-deploy.yml (and the migration job of aws-session.yml) run in the GitHub
# environment aws-nonprod-cd, which has no required reviewer (owner decision 3 Dec 2026 18:36 UTC:
# app updates reach Testing without his approval click). They get their OWN CI role and deployer,
# separate from the session's:
#
#   - the CI role trusts munaxa-platform, environment aws-nonprod-cd, refs/heads/main, and only those
#     two workflow files as they are on main (job_workflow_ref), like the image publishers;
#   - the deployer may plan the whole stack (reads), write nonprod state, update the services'
#     task definition, register and deregister this environment's task definitions, run the five
#     migrate tasks in the nonprod cluster, and pass only the exact task roles the stack's task
#     definitions name, to ECS tasks. No ALB, service create or delete, security-group rule, network
#     placement, IAM, KMS, secret, log, S3 configuration or database change; every deny of the
#     nonprod deployer applies (its whole document is the source of this one's inline policy).
#
# The session deployer only gains the stable ALB name's record (iam_session_edge below); it keeps no
# task-definition, RunTask or other new permission.

variable "testing_edge_dns_name" {
  description = "Testing's stable ALB name (stack/envs/nonprod.tfvars edge_dns_name): the one record name the session deployer may change."
  type        = string
  default     = "testing-edge.munaxa.com"

  validation {
    condition     = can(regex("^[a-z0-9-]+\\.munaxa\\.com$", var.testing_edge_dns_name))
    error_message = "testing_edge_dns_name is one label under munaxa.com."
  }
}

variable "testing_cd_environment" {
  description = "The munaxa-platform GitHub environment of Testing's continuous deployment (no required reviewer)."
  type        = string
  default     = "aws-nonprod-cd"
}

variable "testing_cd_workflows" {
  description = "The only munaxa-platform workflow files (as they are on main) that may use the continuous deployment role."
  type        = list(string)
  default     = ["testing-deploy.yml", "aws-session.yml"]
}

# The roles the nonprod stack's task definitions name (execution and task roles; read from the live
# task definitions on 3 Dec 2026). PassRole is limited to exactly these: a new role in the stack
# means a reviewed change here too.
variable "testing_cd_task_roles" {
  description = "Names (under /munaxa-shared/) of the roles the nonprod task definitions pass to ECS tasks."
  type        = list(string)
  default = [
    "munaxa-nonprod-control-api-execution", "munaxa-nonprod-control-api-task", "munaxa-nonprod-control-migrate-execution",
    "munaxa-nonprod-control-portal-execution", "munaxa-nonprod-db-admin-execution", "munaxa-nonprod-docs-api-execution",
    "munaxa-nonprod-docs-api-task", "munaxa-nonprod-docs-cloud-setup-execution", "munaxa-nonprod-docs-cloud-setup-task", "munaxa-nonprod-docs-db-admin-execution", "munaxa-nonprod-docs-migrate-execution",
    "munaxa-nonprod-docs-provision-execution", "munaxa-nonprod-docs-scanner-execution", "munaxa-nonprod-docs-web-execution",
    "munaxa-nonprod-identity-bootstrap-execution", "munaxa-nonprod-identity-execution", "munaxa-nonprod-identity-migrate-execution",
    "munaxa-nonprod-school-admin-execution", "munaxa-nonprod-school-api-execution", "munaxa-nonprod-school-api-task",
    "munaxa-nonprod-school-cloud-deletion-execution", "munaxa-nonprod-school-cloud-deletion-task",
    "munaxa-nonprod-school-migrate-execution", "munaxa-nonprod-school-provision-execution", "munaxa-nonprod-work-admin-execution",
    "munaxa-nonprod-work-api-execution", "munaxa-nonprod-work-api-task", "munaxa-nonprod-work-demo-execution", "munaxa-nonprod-work-migrate-execution",
    "munaxa-nonprod-work-employee-portal-execution", "munaxa-nonprod-work-manager-portal-execution",
  ]

  validation {
    condition     = alltrue([for r in var.testing_cd_task_roles : can(regex("^munaxa-nonprod-[a-z-]+-(execution|task)$", r))])
    error_message = "Only nonprod execution and task roles."
  }
}

locals {
  testing_cd_migrate_families = ["identity", "control", "docs", "work", "school"]
}

# --- The CI role: munaxa-platform, main, aws-nonprod-cd, the two workflow files ------------------

data "aws_iam_policy_document" "ci_testing_cd_trust" {
  statement {
    actions = ["sts:AssumeRoleWithWebIdentity"]
    principals {
      type        = "Federated"
      identifiers = [data.aws_iam_openid_connect_provider.github.arn]
    }
    condition {
      test     = "StringEquals"
      variable = "${local.oidc}:aud"
      values   = ["sts.amazonaws.com"]
    }
    condition {
      test     = "StringEquals"
      variable = "${local.oidc}:sub"
      values   = ["${local.subject["munaxa-platform"]}:environment:${var.testing_cd_environment}"]
    }
    condition {
      test     = "StringEquals"
      variable = "${local.oidc}:ref"
      values   = ["refs/heads/main"]
    }
    condition {
      test     = "StringEquals"
      variable = "${local.oidc}:job_workflow_ref"
      values   = [for w in var.testing_cd_workflows : "${var.github_owner}/munaxa-platform/.github/workflows/${w}@refs/heads/main"]
    }
  }
}

resource "aws_iam_role" "ci_testing_cd" {
  name                 = "${local.prefix}-ci-nonprod-cd"
  path                 = "/munaxa-shared/bootstrap/"
  assume_role_policy   = data.aws_iam_policy_document.ci_testing_cd_trust.json
  max_session_duration = 3600
}

resource "aws_iam_role_policy" "ci_testing_cd" {
  name = "assume-own-cd-deployer-only"
  role = aws_iam_role.ci_testing_cd.id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect   = "Allow"
      Action   = ["sts:AssumeRole", "sts:SetSourceIdentity"]
      Resource = aws_iam_role.deployer_testing_cd.arn
    }]
  })
}

# --- The deployer ----------------------------------------------------------------------------

data "aws_iam_policy_document" "deployer_testing_cd_trust" {
  statement {
    sid     = "CdCiRoleWithSourceIdentity"
    actions = ["sts:AssumeRole", "sts:SetSourceIdentity"]
    principals {
      type        = "AWS"
      identifiers = [aws_iam_role.ci_testing_cd.arn]
    }
    condition {
      test     = "StringEquals"
      variable = "sts:SourceIdentity"
      values   = ["github-actions"]
    }
  }
}

resource "aws_iam_role" "deployer_testing_cd" {
  name                 = "${local.prefix}-deployer-nonprod-cd"
  path                 = "/munaxa-shared/bootstrap/"
  assume_role_policy   = data.aws_iam_policy_document.deployer_testing_cd_trust.json
  max_session_duration = 3600
}

# Inline: the nonprod deployer's state access and every guardrail, plus the session's denies.
data "aws_iam_policy_document" "deployer_testing_cd_guardrails" {
  source_policy_documents = [data.aws_iam_policy_document.deployer["nonprod"].json]

  statement {
    sid    = "CdNeverSecurityGroupRules"
    effect = "Deny"
    actions = [
      "ec2:AuthorizeSecurityGroupIngress", "ec2:AuthorizeSecurityGroupEgress",
      "ec2:RevokeSecurityGroupIngress", "ec2:RevokeSecurityGroupEgress",
      "ec2:ModifySecurityGroupRules", "ec2:UpdateSecurityGroupRuleDescriptionsIngress",
      "ec2:UpdateSecurityGroupRuleDescriptionsEgress",
    ]
    resources = ["*"]
  }

  statement {
    sid    = "CdNeverNetworkPlacement"
    effect = "Deny"
    actions = [
      "elasticloadbalancing:SetSecurityGroups", "elasticloadbalancing:SetSubnets", "elasticloadbalancing:SetIpAddressType",
      "elasticloadbalancing:Create*", "elasticloadbalancing:Delete*", "elasticloadbalancing:Modify*", "ec2:ModifyNetworkInterfaceAttribute",
      "ec2:CreateSecurityGroup", "ec2:DeleteSecurityGroup", "ecs:CreateService", "ecs:DeleteService",
    ]
    resources = ["*"]
  }
}

resource "aws_iam_role_policy" "deployer_testing_cd" {
  name   = "cd-deployer-guardrails"
  role   = aws_iam_role.deployer_testing_cd.id
  policy = data.aws_iam_policy_document.deployer_testing_cd_guardrails.json
}

# Managed: what a deployment writes.
data "aws_iam_policy_document" "deployer_testing_cd" {
  statement {
    sid       = "CdOwnTaskDefinitions"
    actions   = ["ecs:RegisterTaskDefinition", "ecs:DeregisterTaskDefinition"]
    resources = ["${local.arn.ecs}:task-definition/munaxa-nonprod-*"]
  }

  # RegisterTaskDefinition is also authorized on "*" (as for the full deployer, iam_allow.tf):
  # only with this environment's tags, which the stack's default_tags always send.
  statement {
    sid       = "CdTaskDefinitionsWithOwnTags"
    actions   = ["ecs:RegisterTaskDefinition", "ecs:TagResource"]
    resources = ["*"]
    condition {
      test     = "StringEquals"
      variable = "aws:RequestTag/Project"
      values   = ["munaxa"]
    }
    condition {
      test     = "StringEquals"
      variable = "aws:RequestTag/Environment"
      values   = ["nonprod"]
    }
  }

  # A running Testing moves its services to the new task definitions (never creates or deletes one).
  statement {
    sid       = "CdServicesMoveOnly"
    actions   = ["ecs:UpdateService"]
    resources = ["${local.arn.ecs}:service/munaxa-nonprod/*"]
  }

  statement {
    sid       = "CdMigrations"
    actions   = ["ecs:RunTask"]
    resources = [for p in local.testing_cd_migrate_families : "${local.arn.ecs}:task-definition/munaxa-nonprod-${p}-migrate:*"]
    condition {
      test     = "ArnEquals"
      variable = "ecs:cluster"
      values   = ["${local.arn.ecs}:cluster/munaxa-nonprod"]
    }
  }

  statement {
    sid       = "CdPassTaskRolesOnly"
    actions   = ["iam:PassRole"]
    resources = [for r in var.testing_cd_task_roles : "arn:aws:iam::${var.account_id}:role/munaxa-shared/${r}"]
    condition {
      test     = "StringEquals"
      variable = "iam:PassedToService"
      values   = ["ecs-tasks.amazonaws.com"]
    }
  }
}

resource "aws_iam_policy" "deployer_testing_cd" {
  name        = "${local.prefix}-deployer-nonprod-cd"
  path        = "/munaxa-shared/bootstrap/"
  description = "Testing continuous deployment: task definitions, service moves, migrate tasks, exact task roles; nonprod only"
  policy      = data.aws_iam_policy_document.deployer_testing_cd.json
}

resource "aws_iam_role_policy_attachment" "deployer_testing_cd" {
  for_each = {
    cd      = aws_iam_policy.deployer_testing_cd.arn
    read    = aws_iam_policy.deployer_read.arn
    refresh = aws_iam_policy.deployer_session_read["nonprod"].arn
  }

  role       = aws_iam_role.deployer_testing_cd.name
  policy_arn = each.value
}

# --- The session deployer: the stable ALB name's record only ---------------------------------

data "aws_iam_policy_document" "deployer_session_edge" {
  # The stable ALB name's alias record (stack/edge.tf aws_route53_record.edge): that one name, type A.
  # The Null conditions keep ForAllValues from matching a request without the key.
  statement {
    sid       = "SessionEdgeRecordOnly"
    actions   = ["route53:ChangeResourceRecordSets"]
    resources = ["arn:aws:route53:::hostedzone/*"]
    condition {
      test     = "ForAllValues:StringEquals"
      variable = "route53:ChangeResourceRecordSetsNormalizedRecordNames"
      values   = [var.testing_edge_dns_name]
    }
    condition {
      test     = "ForAllValues:StringEquals"
      variable = "route53:ChangeResourceRecordSetsRecordTypes"
      values   = ["A"]
    }
    condition {
      test     = "Null"
      variable = "route53:ChangeResourceRecordSetsNormalizedRecordNames"
      values   = ["false"]
    }
    condition {
      test     = "Null"
      variable = "route53:ChangeResourceRecordSetsRecordTypes"
      values   = ["false"]
    }
  }
}

resource "aws_iam_policy" "deployer_session_edge" {
  name        = "${local.prefix}-deployer-nonprod-session-edge"
  path        = "/munaxa-shared/bootstrap/"
  description = "Testing session: the stable ALB name's A record only"
  policy      = data.aws_iam_policy_document.deployer_session_edge.json
}

resource "aws_iam_role_policy_attachment" "deployer_session_edge" {
  role       = aws_iam_role.deployer_session["nonprod"].name
  policy_arn = aws_iam_policy.deployer_session_edge.arn
}

output "testing_cd_role_arns" {
  description = "Testing continuous deployment: the CI role and deployer ARNs (hard-coded in testing-deploy.yml and aws-session.yml)."
  value = {
    ci       = aws_iam_role.ci_testing_cd.arn
    deployer = aws_iam_role.deployer_testing_cd.arn
  }
}

# Applied first through the AWS connector (root, 3 Dec 2026), exactly as above; the next bootstrap
# apply in CloudShell adopts them instead of creating them again. The two inline policies need no
# import: creating one is PutRolePolicy, which writes the same document again.
import {
  to = aws_iam_role.ci_testing_cd
  id = "munaxa-shared-ci-nonprod-cd"
}

import {
  to = aws_iam_role.deployer_testing_cd
  id = "munaxa-shared-deployer-nonprod-cd"
}

import {
  to = aws_iam_policy.deployer_testing_cd
  id = "arn:aws:iam::229251310592:policy/munaxa-shared/bootstrap/munaxa-shared-deployer-nonprod-cd"
}

import {
  to = aws_iam_role_policy_attachment.deployer_testing_cd["cd"]
  id = "munaxa-shared-deployer-nonprod-cd/arn:aws:iam::229251310592:policy/munaxa-shared/bootstrap/munaxa-shared-deployer-nonprod-cd"
}

import {
  to = aws_iam_role_policy_attachment.deployer_testing_cd["read"]
  id = "munaxa-shared-deployer-nonprod-cd/arn:aws:iam::229251310592:policy/munaxa-shared/bootstrap/munaxa-shared-deployer-read"
}

import {
  to = aws_iam_role_policy_attachment.deployer_testing_cd["refresh"]
  id = "munaxa-shared-deployer-nonprod-cd/arn:aws:iam::229251310592:policy/munaxa-shared/bootstrap/munaxa-shared-deployer-nonprod-session-read"
}

import {
  to = aws_iam_policy.deployer_session_edge
  id = "arn:aws:iam::229251310592:policy/munaxa-shared/bootstrap/munaxa-shared-deployer-nonprod-session-edge"
}

import {
  to = aws_iam_role_policy_attachment.deployer_session_edge
  id = "munaxa-shared-deployer-nonprod-session/arn:aws:iam::229251310592:policy/munaxa-shared/bootstrap/munaxa-shared-deployer-nonprod-session-edge"
}
