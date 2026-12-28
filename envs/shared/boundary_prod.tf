# Maximum permissions for any role that CI creates in prod.
data "aws_iam_policy_document" "prod_boundary" {
  statement {
    actions   = ["ecr:GetAuthorizationToken"]
    resources = ["*"]
  }

  # Prod reuses the images in the dev repositories.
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
    resources = ["arn:aws:dynamodb:${local.b_region}:${local.b_account}:table/prod-pipeline-jobs"]
  }

  statement {
    actions = ["s3:PutObject", "s3:GetObject"]
    resources = [
      "arn:aws:s3:::prod-pipeline-uploads-*/uploads/*",
      "arn:aws:s3:::prod-pipeline-uploads-*/thumbnails/*",
    ]
  }

  statement {
    actions   = ["sqs:ReceiveMessage", "sqs:DeleteMessage"]
    resources = ["arn:aws:sqs:${local.b_region}:${local.b_account}:prod-pipeline-jobs"]
  }

  statement {
    actions   = ["kms:GenerateDataKey", "kms:Decrypt", "kms:DescribeKey"]
    resources = ["arn:aws:kms:${local.b_region}:${local.b_account}:key/*"]
  }
}

resource "aws_iam_policy" "prod_boundary" {
  name   = "prod-role-boundary"
  policy = data.aws_iam_policy_document.prod_boundary.json
}
