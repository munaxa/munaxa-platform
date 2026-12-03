# Testing continuous deployment (report 2026-12-03-testing-continuous-deployment).
#
# .github/workflows/testing-deploy.yml runs in aws-nonprod-session (no required reviewer) with the
# session CI role and deployer, like aws-session.yml. On top of what a session may do, it may:
#
#   - register and deregister this environment's task definitions (a new image digest replaces a
#     task definition; the workflow refuses any plan that changes more than the images, or anything
#     but task definitions and the services' task definition);
#   - run this environment's five migrate tasks (identity, control, docs, work, school) in the
#     nonprod cluster only, after a new migrate image;
#   - change the one record of Testing's stable ALB name (stack/edge.tf edge_dns_name), type A only,
#     which a session creates at `up` and deletes at `down`.
#
# Nothing else: no IAM, KMS, Secrets Manager, S3 configuration, logs, network, security-group rule or
# database change (those stay with the reviewed aws-terraform.yml path and its approval), and every
# deny the session deployer already carries applies here too. A separate managed policy, so the
# session deployer's inline policy stays under its size limit.

variable "testing_edge_dns_name" {
  description = "Testing's stable ALB name (stack/envs/nonprod.tfvars edge_dns_name): the one record name the session deployer may change."
  type        = string
  default     = "testing-edge.munaxa.com"

  validation {
    condition     = can(regex("^[a-z0-9-]+\\.munaxa\\.com$", var.testing_edge_dns_name))
    error_message = "testing_edge_dns_name is one label under munaxa.com."
  }
}

locals {
  testing_cd_migrate_families = ["identity", "control", "docs", "work", "school"]
}

data "aws_iam_policy_document" "deployer_session_cd" {
  for_each = var.session_environments

  # A new image digest replaces the task definition: register the new revision, deregister the old.
  # Only this environment's families (stack/ names them munaxa-<env>-*).
  statement {
    sid       = "CdOwnTaskDefinitions"
    actions   = ["ecs:RegisterTaskDefinition", "ecs:DeregisterTaskDefinition"]
    resources = ["${local.arn.ecs}:task-definition/munaxa-${each.key}-*"]
  }

  # RegisterTaskDefinition is also authorized on "*" (as for the full deployer, iam_allow.tf
  # tagged_creates): only with this environment's tags, which the stack's default_tags always send.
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
      values   = [each.key]
    }
  }

  # The five migrate tasks, in this environment's cluster only. The task's roles are passed by
  # SessionPassOwnRoles (munaxa-<env>-* to ecs-tasks only).
  statement {
    sid       = "CdMigrations"
    actions   = ["ecs:RunTask"]
    resources = [for p in local.testing_cd_migrate_families : "${local.arn.ecs}:task-definition/munaxa-${each.key}-${p}-migrate:*"]
    condition {
      test     = "ArnEquals"
      variable = "ecs:cluster"
      values   = ["${local.arn.ecs}:cluster/munaxa-${each.key}"]
    }
  }

  # The stable ALB name's alias record (stack/edge.tf aws_route53_record.edge): that one name, type A.
  # The Null conditions keep ForAllValues from matching a request without the key.
  statement {
    sid       = "CdEdgeRecordOnly"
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

resource "aws_iam_policy" "deployer_session_cd" {
  for_each = var.session_environments

  name        = "${local.prefix}-deployer-${each.key}-session-cd"
  path        = "/munaxa-shared/bootstrap/"
  description = "Testing continuous deployment: task definitions, migrate tasks and the stable ALB record, on ${each.key} only"
  policy      = data.aws_iam_policy_document.deployer_session_cd[each.key].json
}

resource "aws_iam_role_policy_attachment" "deployer_session_cd" {
  for_each = var.session_environments

  role       = aws_iam_role.deployer_session[each.key].name
  policy_arn = aws_iam_policy.deployer_session_cd[each.key].arn
}

# Applied first through the AWS connector (root, 3 Dec 2026), exactly as above; the next bootstrap
# apply in CloudShell adopts both instead of creating them again.
import {
  to = aws_iam_policy.deployer_session_cd["nonprod"]
  id = "arn:aws:iam::229251310592:policy/munaxa-shared/bootstrap/munaxa-shared-deployer-nonprod-session-cd"
}

import {
  to = aws_iam_role_policy_attachment.deployer_session_cd["nonprod"]
  id = "munaxa-shared-deployer-nonprod-session/arn:aws:iam::229251310592:policy/munaxa-shared/bootstrap/munaxa-shared-deployer-nonprod-session-cd"
}
