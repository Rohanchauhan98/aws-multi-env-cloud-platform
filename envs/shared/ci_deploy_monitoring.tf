# Extra deploy permissions for monitoring.
data "aws_iam_policy_document" "deploy_monitoring" {
  statement {
    actions   = ["sns:CreateTopic", "sns:DeleteTopic", "sns:SetTopicAttributes", "sns:TagResource", "sns:UntagResource"]
    resources = ["arn:aws:sns:${local.d_arn}:dev-*"]
  }
  statement {
    actions   = ["cloudwatch:PutMetricAlarm", "cloudwatch:DeleteAlarms", "cloudwatch:TagResource", "cloudwatch:UntagResource"]
    resources = ["arn:aws:cloudwatch:${local.d_arn}:alarm:dev-*"]
  }
}

resource "aws_iam_role_policy" "deploy_monitoring" {
  name   = "dev-deploy-monitoring"
  role   = aws_iam_role.deploy.id
  policy = data.aws_iam_policy_document.deploy_monitoring.json
}
