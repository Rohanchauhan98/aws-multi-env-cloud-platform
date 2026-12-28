# Role that GitHub Actions uses to apply envs/prod, after approval.
locals {
  p_arn      = "${local.b_region}:${local.b_account}"
  p_state    = "arn:aws:s3:::rohan-tfstate-multienv-34567/prod/terraform.tfstate"
  p_boundary = aws_iam_policy.prod_boundary.arn
  p_roles    = [for r in ["ecs-execution", "api-task", "worker-task"] : "arn:aws:iam::${local.b_account}:role/prod-${r}"]
}

data "aws_iam_policy_document" "deploy_prod_trust" {
  statement {
    actions = ["sts:AssumeRoleWithWebIdentity"]
    principals {
      type        = "Federated"
      identifiers = ["arn:aws:iam::${local.b_account}:oidc-provider/token.actions.githubusercontent.com"]
    }
    condition {
      test     = "StringEquals"
      variable = "token.actions.githubusercontent.com:aud"
      values   = ["sts.amazonaws.com"]
    }
    condition {
      test     = "StringEquals"
      variable = "token.actions.githubusercontent.com:sub"
      values   = ["repo:Rohanchauhan98@${var.github_owner_id}/aws-multi-env-cloud-platform@${var.github_repo_id}:environment:prod"]
    }
  }
}

data "aws_iam_policy_document" "deploy_prod" {
  statement {
    actions   = ["s3:PutObject"]
    resources = [local.p_state, "${local.p_state}.tflock"]
  }
  statement {
    actions   = ["s3:DeleteObject"]
    resources = ["${local.p_state}.tflock"]
  }
  statement {
    actions = [
      "ec2:*Vpc", "ec2:ModifyVpcAttribute", "ec2:*VpcEndpoint", "ec2:DeleteVpcEndpoints",
      "ec2:*Subnet", "ec2:ModifySubnetAttribute", "ec2:*InternetGateway",
      "ec2:*Route", "ec2:*RouteTable", "ec2:ReplaceRouteTableAssociation",
      "ec2:AllocateAddress", "ec2:ReleaseAddress", "ec2:DisassociateAddress", "ec2:*NatGateway",
      "ec2:*SecurityGroup", "ec2:*SecurityGroupIngress", "ec2:*SecurityGroupEgress",
      "ec2:ModifySecurityGroupRules", "ec2:CreateTags", "ec2:DeleteTags",
      "elasticloadbalancing:*", "ecs:*", "kms:CreateKey",
    ]
    resources = ["*"]
    condition {
      test     = "StringEquals"
      variable = "aws:RequestedRegion"
      values   = [local.b_region]
    }
  }
  statement {
    actions   = ["logs:CreateLogGroup", "logs:DeleteLogGroup", "logs:*RetentionPolicy", "logs:TagResource", "logs:UntagResource"]
    resources = ["arn:aws:logs:${local.p_arn}:log-group:*"]
  }
  statement {
    actions   = ["dynamodb:CreateTable", "dynamodb:DeleteTable", "dynamodb:UpdateTable", "dynamodb:UpdateContinuousBackups", "dynamodb:UpdateTimeToLive", "dynamodb:TagResource", "dynamodb:UntagResource"]
    resources = ["arn:aws:dynamodb:${local.p_arn}:table/prod-pipeline-*"]
  }
  statement {
    actions   = ["sqs:CreateQueue", "sqs:DeleteQueue", "sqs:SetQueueAttributes", "sqs:TagQueue", "sqs:UntagQueue"]
    resources = ["arn:aws:sqs:${local.p_arn}:prod-pipeline-*"]
  }
  statement {
    actions   = ["s3:CreateBucket", "s3:DeleteBucket", "s3:PutBucket*", "s3:PutEncryptionConfiguration", "s3:PutLifecycleConfiguration"]
    resources = ["arn:aws:s3:::prod-pipeline-*"]
  }
  statement {
    actions   = ["kms:CreateAlias", "kms:UpdateAlias", "kms:DeleteAlias", "kms:PutKeyPolicy", "kms:EnableKeyRotation", "kms:DisableKeyRotation", "kms:UpdateKeyDescription", "kms:TagResource", "kms:UntagResource", "kms:ScheduleKeyDeletion"]
    resources = ["arn:aws:kms:${local.p_arn}:key/*", "arn:aws:kms:${local.p_arn}:alias/prod-*"]
  }
  statement {
    actions   = ["kms:CreateGrant"]
    resources = ["arn:aws:kms:${local.p_arn}:key/*"]
    condition {
      test     = "Bool"
      variable = "kms:GrantIsForAWSResource"
      values   = ["true"]
    }
  }
  statement {
    actions   = ["iam:CreateRole", "iam:PutRolePolicy", "iam:DeleteRolePolicy", "iam:PutRolePermissionsBoundary"]
    resources = local.p_roles
    condition {
      test     = "StringEquals"
      variable = "iam:PermissionsBoundary"
      values   = [local.p_boundary]
    }
  }
  statement {
    actions   = ["iam:DeleteRole", "iam:UpdateRole", "iam:UpdateAssumeRolePolicy", "iam:TagRole", "iam:UntagRole"]
    resources = local.p_roles
  }
  statement {
    actions   = ["iam:PassRole"]
    resources = local.p_roles
    condition {
      test     = "StringEquals"
      variable = "iam:PassedToService"
      values   = ["ecs-tasks.amazonaws.com"]
    }
  }
  statement {
    actions   = ["iam:CreateServiceLinkedRole"]
    resources = ["arn:aws:iam::${local.b_account}:role/aws-service-role/*"]
    condition {
      test     = "StringEquals"
      variable = "iam:AWSServiceName"
      values   = ["ecs.amazonaws.com", "elasticloadbalancing.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "deploy_prod" {
  name               = "github-ci-deploy-prod"
  assume_role_policy = data.aws_iam_policy_document.deploy_prod_trust.json
}

resource "aws_iam_role_policy_attachment" "deploy_prod_read" {
  role       = aws_iam_role.deploy_prod.name
  policy_arn = "arn:aws:iam::aws:policy/ReadOnlyAccess"
}

resource "aws_iam_role_policy" "deploy_prod" {
  name   = "prod-deploy"
  role   = aws_iam_role.deploy_prod.id
  policy = data.aws_iam_policy_document.deploy_prod.json
}

output "ci_deploy_prod_role_arn" {
  value = aws_iam_role.deploy_prod.arn
}


# Extra deploy permissions for monitoring.
data "aws_iam_policy_document" "deploy_prod_monitoring" {
  statement {
    actions   = ["sns:CreateTopic", "sns:DeleteTopic", "sns:SetTopicAttributes", "sns:TagResource", "sns:UntagResource"]
    resources = ["arn:aws:sns:${local.p_arn}:prod-*"]
  }
  statement {
    actions   = ["cloudwatch:PutMetricAlarm", "cloudwatch:DeleteAlarms", "cloudwatch:TagResource", "cloudwatch:UntagResource"]
    resources = ["arn:aws:cloudwatch:${local.p_arn}:alarm:prod-*"]
  }
}

resource "aws_iam_role_policy" "deploy_prod_monitoring" {
  name   = "prod-deploy-monitoring"
  role   = aws_iam_role.deploy_prod.id
  policy = data.aws_iam_policy_document.deploy_prod_monitoring.json
}
