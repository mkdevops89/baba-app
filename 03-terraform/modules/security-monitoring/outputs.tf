output "security_alert_topic_arn" {
  description = "ARN of the encrypted security alert SNS topic."
  value       = aws_sns_topic.security_alerts.arn
}

output "security_alert_topic_name" {
  description = "Name of the security alert SNS topic."
  value       = aws_sns_topic.security_alerts.name
}

output "security_dashboard_name" {
  description = "Name of the CloudWatch security operations dashboard."
  value       = aws_cloudwatch_dashboard.security.dashboard_name
}

output "security_alarm_arns" {
  description = "ARNs of the CloudTrail security alarms."
  value = {
    for detection_key, alarm in aws_cloudwatch_metric_alarm.security :
    detection_key => alarm.arn
  }
}

output "security_alert_kms_key_arn" {
  description = "ARN of the KMS key protecting security notifications."
  value       = aws_kms_key.security_alerts.arn
}

output "guardduty_detector_id" {
  description = "GuardDuty detector ID, or null when GuardDuty is disabled."
  value       = try(aws_guardduty_detector.security[0].id, null)
}

output "guardduty_event_rule_arn" {
  description = "ARN of the GuardDuty finding rule, or null when disabled."
  value       = try(aws_cloudwatch_event_rule.guardduty_findings[0].arn, null)
}
