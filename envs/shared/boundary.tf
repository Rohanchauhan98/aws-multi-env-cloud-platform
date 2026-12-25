# Maximum permissions for any role that CI creates in dev.
data "aws_caller_identity" "boundary" {}
data "aws_region" "boundary" {}

locals {
  b_account = data.aws_caller_identity.boundary.account_id
  b_region  = data.aws_region.boundary.region
}

data "aws_iam_policy_document" "dev_boundary" {
  statement {
    actions   = ["ecr:GetAuthorizationToken"]
    resources = ["*"]
  }

  statement {
    actions = ["ecr:BatchCheckLayerAvailability", "ecr:GetDownloadUrlForLayer", "ecr:BatchGetImage"]
    resources = [
      "arn:aws:ecr:${local.b_region}:${local.b_account}:repository/dev-api",
      "arn:aws:ecr:${local.b_region}:${local.b_account}:repository/dev-worker",
    ]
  }

  statement {
    actions   = ["logs:CreateLogStream", "logs:PutLogEvents"]
    resources = ["arn:aws:logs:${local.b_region}:${local.b_account}:log-group:*"]
  }

  statement {
    actions   = ["dynamodb:PutItem", "dynamodb:GetItem", "dynamodb:UpdateItem"]
    resources = ["arn:aws:dynamodb:${local.b_region}:${local.b_account}:table/dev-pipeline-jobs"]
  }

  statement {
    actions = ["s3:PutObject", "s3:GetObject"]
    resources = [
      "arn:aws:s3:::dev-pipeline-uploads-*/uploads/*",
      "arn:aws:s3:::dev-pipeline-uploads-*/thumbnails/*",
    ]
  }

  statement {
    actions   = ["sqs:ReceiveMessage", "sqs:DeleteMessage"]
    resources = ["arn:aws:sqs:${local.b_region}:${local.b_account}:dev-pipeline-jobs"]
  }

  statement {
    actions   = ["kms:GenerateDataKey", "kms:Decrypt", "kms:DescribeKey"]
    resources = ["arn:aws:kms:${local.b_region}:${local.b_account}:key/*"]
  }
}

resource "aws_iam_policy" "dev_boundary" {
  name   = "dev-role-boundary"
  policy = data.aws_iam_policy_document.dev_boundary.json
}
