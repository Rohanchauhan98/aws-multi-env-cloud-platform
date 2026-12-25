# Role that GitHub Actions uses to apply envs/dev, after approval.
locals {
  d_arn      = "${local.b_region}:${local.b_account}"
  d_state    = "arn:aws:s3:::rohan-tfstate-multienv-34567/dev/terraform.tfstate"
  d_boundary = aws_iam_policy.dev_boundary.arn
  d_roles    = [for r in ["ecs-execution", "api-task", "worker-task"] : "arn:aws:iam::${local.b_account}:role/dev-${r}"]
}

data "aws_iam_policy_document" "deploy_trust" {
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
      values   = ["repo:Rohanchauhan98@${var.github_owner_id}/aws-multi-env-cloud-platform@${var.github_repo_id}:environment:dev"]
    }
  }
}

data "aws_iam_policy_document" "deploy" {
  statement {
    actions   = ["s3:PutObject"]
    resources = [local.d_state, "${local.d_state}.tflock"]
  }
  statement {
    actions   = ["s3:DeleteObject"]
    resources = ["${local.d_state}.tflock"]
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
    resources = ["arn:aws:logs:${local.d_arn}:log-group:*"]
  }
  statement {
    actions   = ["dynamodb:CreateTable", "dynamodb:DeleteTable", "dynamodb:UpdateTable", "dynamodb:UpdateContinuousBackups", "dynamodb:UpdateTimeToLive", "dynamodb:TagResource", "dynamodb:UntagResource"]
    resources = ["arn:aws:dynamodb:${local.d_arn}:table/dev-pipeline-*"]
  }
  statement {
    actions   = ["sqs:CreateQueue", "sqs:DeleteQueue", "sqs:SetQueueAttributes", "sqs:TagQueue", "sqs:UntagQueue"]
    resources = ["arn:aws:sqs:${local.d_arn}:dev-pipeline-*"]
  }
  statement {
    actions   = ["s3:CreateBucket", "s3:DeleteBucket", "s3:PutBucket*", "s3:PutEncryptionConfiguration", "s3:PutLifecycleConfiguration"]
    resources = ["arn:aws:s3:::dev-pipeline-*"]
  }
  statement {
    actions   = ["ecr:CreateRepository", "ecr:DeleteRepository", "ecr:*LifecyclePolicy", "ecr:PutImageTagMutability", "ecr:PutImageScanningConfiguration", "ecr:TagResource", "ecr:UntagResource"]
    resources = ["arn:aws:ecr:${local.d_arn}:repository/dev-*"]
  }
  statement {
    actions   = ["kms:CreateAlias", "kms:UpdateAlias", "kms:DeleteAlias", "kms:PutKeyPolicy", "kms:EnableKeyRotation", "kms:DisableKeyRotation", "kms:UpdateKeyDescription", "kms:TagResource", "kms:UntagResource", "kms:ScheduleKeyDeletion"]
    resources = ["arn:aws:kms:${local.d_arn}:key/*", "arn:aws:kms:${local.d_arn}:alias/dev-*"]
  }
  statement {
    actions   = ["kms:CreateGrant"]
    resources = ["arn:aws:kms:${local.d_arn}:key/*"]
    condition {
      test     = "Bool"
      variable = "kms:GrantIsForAWSResource"
      values   = ["true"]
    }
  }
  statement {
    actions   = ["iam:CreateRole", "iam:PutRolePolicy", "iam:DeleteRolePolicy", "iam:PutRolePermissionsBoundary"]
    resources = local.d_roles
    condition {
      test     = "StringEquals"
      variable = "iam:PermissionsBoundary"
      values   = [local.d_boundary]
    }
  }
  statement {
    actions   = ["iam:DeleteRole", "iam:UpdateRole", "iam:UpdateAssumeRolePolicy", "iam:TagRole", "iam:UntagRole"]
    resources = local.d_roles
  }
  statement {
    actions   = ["iam:PassRole"]
    resources = local.d_roles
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

resource "aws_iam_role" "deploy" {
  name               = "github-ci-deploy"
  assume_role_policy = data.aws_iam_policy_document.deploy_trust.json
}

resource "aws_iam_role_policy_attachment" "deploy_read" {
  role       = aws_iam_role.deploy.name
  policy_arn = "arn:aws:iam::aws:policy/ReadOnlyAccess"
}

resource "aws_iam_role_policy" "deploy" {
  name   = "dev-deploy"
  role   = aws_iam_role.deploy.id
  policy = data.aws_iam_policy_document.deploy.json
}

output "ci_deploy_role_arn" {
  value = aws_iam_role.deploy.arn
}
