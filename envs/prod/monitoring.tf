resource "aws_sns_topic" "alerts" {
  name = "prod-alerts"
}

resource "aws_cloudwatch_metric_alarm" "dlq" {
  alarm_name          = "prod-dlq-not-empty"
  alarm_description   = "A job failed 3 times and is in the dead-letter queue."
  namespace           = "AWS/SQS"
  metric_name         = "ApproximateNumberOfMessagesVisible"
  dimensions          = { QueueName = element(split(":", module.pipeline.dlq_arn), 5) }
  statistic           = "Maximum"
  period              = 300
  evaluation_periods  = 1
  threshold           = 0
  comparison_operator = "GreaterThanThreshold"
  treat_missing_data  = "notBreaching"
  alarm_actions       = [aws_sns_topic.alerts.arn]
}
