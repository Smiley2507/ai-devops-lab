output "self_heal_alarm_name" {
  description = "Alarm whose ALARM state triggers self-healing."
  value       = aws_cloudwatch_metric_alarm.error_rate_self_heal.alarm_name
}

output "alerts_topic_arn" {
  description = "SNS topic for escalations, audit messages and insights."
  value       = aws_sns_topic.alerts.arn
}

output "alerts_kms_key_arn" {
  description = "KMS key encrypting the alerts topic."
  value       = aws_kms_key.alerts.arn
}

output "dashboard_name" {
  description = "Golden Signals dashboard name."
  value       = aws_cloudwatch_dashboard.golden_signals.dashboard_name
}
