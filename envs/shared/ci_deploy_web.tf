# Extra deploy permissions for the frontend.
data "aws_iam_policy_document" "deploy_web" {
  statement {
    actions = [
      "cloudfront:CreateDistribution", "cloudfront:UpdateDistribution", "cloudfront:DeleteDistribution",
      "cloudfront:CreateOriginAccessControl", "cloudfront:UpdateOriginAccessControl", "cloudfront:DeleteOriginAccessControl",
      "cloudfront:TagResource", "cloudfront:UntagResource",
    ]
    resources = ["*"]
  }
  statement {
    actions   = ["s3:PutObject", "s3:DeleteObject", "s3:DeleteObjectVersion", "s3:DeleteBucketPolicy"]
    resources = ["arn:aws:s3:::dev-pipeline-web-*", "arn:aws:s3:::dev-pipeline-web-*/*"]
  }
}

resource "aws_iam_role_policy" "deploy_web" {
  name   = "dev-deploy-web"
  role   = aws_iam_role.deploy.id
  policy = data.aws_iam_policy_document.deploy_web.json
}
