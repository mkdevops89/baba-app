data "aws_caller_identity" "current" {}

data "aws_region" "current" {}

locals {
  metric_namespace = "BabaApp/Security"

  detections = {
    unauthorized_api_calls = {
      filter_name = "${var.project_name}-${var.environment}-unauthorized-api-calls"
      metric_name = "UnauthorizedApiCalls"
      alarm_name  = "${var.project_name}-${var.environment}-unauthorized-api-calls"
      description = "Detects denied and unauthorized AWS API calls."
      pattern     = "{ ($.errorCode = \"*UnauthorizedOperation\") || ($.errorCode = \"AccessDenied*\") }"
    }

    root_account_usage = {
      filter_name = "${var.project_name}-${var.environment}-root-account-usage"
      metric_name = "RootAccountUsage"
      alarm_name  = "${var.project_name}-${var.environment}-root-account-usage"
      description = "Detects direct AWS root-account activity."
      pattern     = "{ $.userIdentity.type = \"Root\" && $.userIdentity.invokedBy NOT EXISTS && $.eventType != \"AwsServiceEvent\" }"
    }

    console_login_without_mfa = {
      filter_name = "${var.project_name}-${var.environment}-console-login-without-mfa"
      metric_name = "ConsoleLoginWithoutMfa"
      alarm_name  = "${var.project_name}-${var.environment}-console-login-without-mfa"
      description = "Detects AWS Management Console logins without MFA."
      pattern     = "{ ($.eventName = \"ConsoleLogin\") && ($.additionalEventData.MFAUsed != \"Yes\") }"
    }

    iam_changes = {
      filter_name = "${var.project_name}-${var.environment}-iam-changes"
      metric_name = "IamChanges"
      alarm_name  = "${var.project_name}-${var.environment}-iam-changes"
      description = "Detects changes to IAM users, roles, groups, and policies."
      pattern     = "{ ($.eventSource = \"iam.amazonaws.com\") && (($.eventName = \"CreateUser\") || ($.eventName = \"DeleteUser\") || ($.eventName = \"CreateRole\") || ($.eventName = \"DeleteRole\") || ($.eventName = \"PutUserPolicy\") || ($.eventName = \"PutRolePolicy\") || ($.eventName = \"AttachUserPolicy\") || ($.eventName = \"AttachRolePolicy\") || ($.eventName = \"UpdateAssumeRolePolicy\")) }"
    }

    cloudtrail_changes = {
      filter_name = "${var.project_name}-${var.environment}-cloudtrail-changes"
      metric_name = "CloudTrailChanges"
      alarm_name  = "${var.project_name}-${var.environment}-cloudtrail-changes"
      description = "Detects changes that could disable or alter CloudTrail."
      pattern     = "{ ($.eventSource = \"cloudtrail.amazonaws.com\") && (($.eventName = \"CreateTrail\") || ($.eventName = \"UpdateTrail\") || ($.eventName = \"DeleteTrail\") || ($.eventName = \"StartLogging\") || ($.eventName = \"StopLogging\") || ($.eventName = \"PutEventSelectors\")) }"
    }

    kms_key_changes = {
      filter_name = "${var.project_name}-${var.environment}-kms-key-changes"
      metric_name = "KmsKeyChanges"
      alarm_name  = "${var.project_name}-${var.environment}-kms-key-changes"
      description = "Detects KMS key disabling and deletion scheduling."
      pattern     = "{ ($.eventSource = \"kms.amazonaws.com\") && (($.eventName = \"DisableKey\") || ($.eventName = \"ScheduleKeyDeletion\") || ($.eventName = \"CancelKeyDeletion\")) }"
    }

    network_security_changes = {
      filter_name = "${var.project_name}-${var.environment}-network-security-changes"
      metric_name = "NetworkSecurityChanges"
      alarm_name  = "${var.project_name}-${var.environment}-network-security-changes"
      description = "Detects security-group and network ACL modifications."
      pattern     = "{ ($.eventName = \"AuthorizeSecurityGroupIngress\") || ($.eventName = \"AuthorizeSecurityGroupEgress\") || ($.eventName = \"RevokeSecurityGroupIngress\") || ($.eventName = \"RevokeSecurityGroupEgress\") || ($.eventName = \"CreateNetworkAclEntry\") || ($.eventName = \"DeleteNetworkAclEntry\") || ($.eventName = \"ReplaceNetworkAclEntry\") }"
    }

    s3_security_changes = {
      filter_name = "${var.project_name}-${var.environment}-s3-security-changes"
      metric_name = "S3SecurityChanges"
      alarm_name  = "${var.project_name}-${var.environment}-s3-security-changes"
      description = "Detects changes to S3 policies and public-access controls."
      pattern     = "{ ($.eventSource = \"s3.amazonaws.com\") && (($.eventName = \"PutBucketPolicy\") || ($.eventName = \"DeleteBucketPolicy\") || ($.eventName = \"PutBucketAcl\") || ($.eventName = \"PutBucketPublicAccessBlock\") || ($.eventName = \"DeletePublicAccessBlock\")) }"
    }
  }
}

data "aws_iam_policy_document" "security_alerts_kms" {
  statement {
    sid    = "EnableAccountAdministration"
    effect = "Allow"

    principals {
      type = "AWS"

      identifiers = [
        "arn:aws:iam::${data.aws_caller_identity.current.account_id}:root"
      ]
    }

    actions   = ["kms:*"]
    resources = ["*"]
  }

  statement {
    sid    = "AllowCloudWatchAlarmEncryption"
    effect = "Allow"

    principals {
      type        = "Service"
      identifiers = ["cloudwatch.amazonaws.com"]
    }

    actions = [
      "kms:Decrypt",
      "kms:GenerateDataKey*"
    ]

    resources = ["*"]

    condition {
      test     = "StringEquals"
      variable = "aws:SourceAccount"

      values = [
        data.aws_caller_identity.current.account_id
      ]
    }

    condition {
      test     = "ArnLike"
      variable = "aws:SourceArn"

      values = [
        "arn:aws:cloudwatch:${data.aws_region.current.region}:${data.aws_caller_identity.current.account_id}:alarm:${var.project_name}-${var.environment}-*"
      ]
    }
  }

  statement {
    sid    = "AllowEventBridgeEncryption"
    effect = "Allow"

    principals {
      type        = "Service"
      identifiers = ["events.amazonaws.com"]
    }

    actions = [
      "kms:Decrypt",
      "kms:GenerateDataKey*"
    ]

    resources = ["*"]
  }
}

resource "aws_kms_key" "security_alerts" {
  description             = "KMS key for Baba App security alert notifications"
  deletion_window_in_days = 30
  enable_key_rotation     = true
  policy                  = data.aws_iam_policy_document.security_alerts_kms.json

  tags = {
    Name  = "${var.project_name}-${var.environment}-security-alerts"
    Phase = var.phase
  }
}

resource "aws_kms_alias" "security_alerts" {
  name          = "alias/${var.project_name}-${var.environment}-security-alerts"
  target_key_id = aws_kms_key.security_alerts.key_id
}

resource "aws_sns_topic" "security_alerts" {
  name              = "${var.project_name}-${var.environment}-security-alerts"
  kms_master_key_id = aws_kms_key.security_alerts.arn
  signature_version = 2

  tags = {
    Name  = "${var.project_name}-${var.environment}-security-alerts"
    Phase = var.phase
  }
}

data "aws_iam_policy_document" "security_alerts_topic" {
  statement {
    sid    = "AccountAdministration"
    effect = "Allow"

    principals {
      type = "AWS"

      identifiers = [
        "arn:aws:iam::${data.aws_caller_identity.current.account_id}:root"
      ]
    }

    actions = [
      "SNS:GetTopicAttributes",
      "SNS:SetTopicAttributes",
      "SNS:AddPermission",
      "SNS:RemovePermission",
      "SNS:DeleteTopic",
      "SNS:Subscribe",
      "SNS:ListSubscriptionsByTopic",
      "SNS:Publish"
    ]
    resources = [aws_sns_topic.security_alerts.arn]
  }

  statement {
    sid    = "AllowCloudWatchAlarmPublishing"
    effect = "Allow"

    principals {
      type        = "Service"
      identifiers = ["cloudwatch.amazonaws.com"]
    }

    actions   = ["SNS:Publish"]
    resources = [aws_sns_topic.security_alerts.arn]

    condition {
      test     = "StringEquals"
      variable = "aws:SourceAccount"

      values = [
        data.aws_caller_identity.current.account_id
      ]
    }

    condition {
      test     = "ArnLike"
      variable = "aws:SourceArn"

      values = [
        "arn:aws:cloudwatch:${data.aws_region.current.region}:${data.aws_caller_identity.current.account_id}:alarm:${var.project_name}-${var.environment}-*"
      ]
    }
  }

  statement {
    sid    = "AllowEventBridgePublishing"
    effect = "Allow"

    principals {
      type        = "Service"
      identifiers = ["events.amazonaws.com"]
    }

    actions   = ["SNS:Publish"]
    resources = [aws_sns_topic.security_alerts.arn]

    condition {
      test     = "StringEquals"
      variable = "aws:SourceAccount"

      values = [
        data.aws_caller_identity.current.account_id
      ]
    }

    condition {
      test     = "ArnLike"
      variable = "aws:SourceArn"

      values = [
        "arn:aws:events:${data.aws_region.current.region}:${data.aws_caller_identity.current.account_id}:rule/${var.project_name}-${var.environment}-*"
      ]
    }
  }
}

resource "aws_sns_topic_policy" "security_alerts" {
  arn    = aws_sns_topic.security_alerts.arn
  policy = data.aws_iam_policy_document.security_alerts_topic.json
}

resource "aws_sns_topic_subscription" "email" {
  count = var.alert_email == null ? 0 : 1

  topic_arn = aws_sns_topic.security_alerts.arn
  protocol  = "email"
  endpoint  = var.alert_email
}

resource "aws_cloudwatch_log_metric_filter" "security" {
  for_each = local.detections

  name           = each.value.filter_name
  pattern        = each.value.pattern
  log_group_name = var.cloudtrail_log_group_name

  metric_transformation {
    name          = each.value.metric_name
    namespace     = local.metric_namespace
    value         = "1"
    default_value = "0"
  }
}

resource "aws_cloudwatch_metric_alarm" "security" {
  for_each = local.detections

  alarm_name          = each.value.alarm_name
  alarm_description   = each.value.description
  comparison_operator = "GreaterThanOrEqualToThreshold"
  evaluation_periods  = 1
  metric_name         = each.value.metric_name
  namespace           = local.metric_namespace
  period              = 300
  statistic           = "Sum"
  threshold           = 1
  treat_missing_data  = "notBreaching"
  actions_enabled     = true

  alarm_actions = [
    aws_sns_topic.security_alerts.arn
  ]

  tags = {
    Name  = each.value.alarm_name
    Phase = var.phase
  }

  depends_on = [
    aws_cloudwatch_log_metric_filter.security,
    aws_sns_topic_policy.security_alerts
  ]
}

resource "aws_cloudwatch_dashboard" "security" {
  dashboard_name = "${var.project_name}-${var.environment}-security-operations"

  dashboard_body = jsonencode({
    start = "-PT24H"

    widgets = [
      {
        type   = "metric"
        x      = 0
        y      = 0
        width  = 24
        height = 9

        properties = {
          title   = "Baba App Security Events"
          view    = "timeSeries"
          stacked = false
          region  = data.aws_region.current.region
          period  = 300
          stat    = "Sum"

          metrics = [
            for detection_key in sort(keys(local.detections)) : [
              local.metric_namespace,
              local.detections[detection_key].metric_name,
              {
                label = local.detections[detection_key].description
              }
            ]
          ]
        }
      },
      {
        type   = "alarm"
        x      = 0
        y      = 9
        width  = 24
        height = 6

        properties = {
          title = "Security Alarm Status"

          alarms = [
            for detection_key in sort(keys(local.detections)) :
            aws_cloudwatch_metric_alarm.security[detection_key].arn
          ]
        }
      }
    ]
  })
}

# -----------------------------------------------------------------------------
# GuardDuty threat detection
# -----------------------------------------------------------------------------
# Disabled by default so that enabling GuardDuty, starting its trial, and
# accepting its ongoing cost remains an explicit deployment decision.
resource "aws_guardduty_detector" "security" {
  count = var.enable_guardduty ? 1 : 0

  enable                       = true
  finding_publishing_frequency = "FIFTEEN_MINUTES"

  #checkov:skip=CKV2_AWS_3:SEC-EXC-026 dev detector only; organization-wide configuration deferred through 2026-12-31.

  tags = {
    Name        = "${var.project_name}-${var.environment}-guardduty"
    Project     = var.project_name
    Environment = var.environment
    Phase       = var.phase
    ManagedBy   = "Terraform"
  }
}

# Forward MEDIUM, HIGH, and CRITICAL GuardDuty findings to the existing
# encrypted security-alert topic. The complete event is retained so that
# it can later be ingested by Microsoft Sentinel or another SIEM.
resource "aws_cloudwatch_event_rule" "guardduty_findings" {
  count = var.enable_guardduty ? 1 : 0

  name        = "${var.project_name}-${var.environment}-guardduty-findings"
  description = "Routes GuardDuty findings with severity 4 or greater."

  event_pattern = jsonencode({
    source        = ["aws.guardduty"]
    "detail-type" = ["GuardDuty Finding"]

    detail = {
      severity = [
        {
          numeric = [">=", 4]
        }
      ]
    }
  })

  tags = {
    Project     = var.project_name
    Environment = var.environment
    Phase       = var.phase
    ManagedBy   = "Terraform"
  }
}

resource "aws_cloudwatch_event_target" "guardduty_security_alerts" {
  count = var.enable_guardduty ? 1 : 0

  rule      = aws_cloudwatch_event_rule.guardduty_findings[0].name
  target_id = "EncryptedSecurityAlertTopic"
  arn       = aws_sns_topic.security_alerts.arn

  depends_on = [
    aws_sns_topic_policy.security_alerts
  ]
}

# Explicitly manage every optional protection plan. An empty enabled set
# prevents first-time GuardDuty activation from leaving optional, potentially
# billable plans enabled after the free trial.
locals {
  guardduty_optional_features = toset([
    "S3_DATA_EVENTS",
    "EKS_AUDIT_LOGS",
    "EBS_MALWARE_PROTECTION",
    "RDS_LOGIN_EVENTS",
    "LAMBDA_NETWORK_LOGS",
    "RUNTIME_MONITORING",
    "AI_PROTECTION",
    "AI_ANALYST"
  ])
}

resource "aws_guardduty_detector_feature" "optional" {
  for_each = var.enable_guardduty ? local.guardduty_optional_features : toset([])

  detector_id = aws_guardduty_detector.security[0].id
  name        = each.value

  status = contains(
    var.guardduty_enabled_features,
    each.value
  ) ? "ENABLED" : "DISABLED"

  lifecycle {
    # AWS returns service-managed disabled subconfigurations for RDS and
    # Runtime Monitoring. AWS provider 6.62 does not yet accept every value
    # returned by the GuardDuty API, including RDS_DATA_RISK.
    ignore_changes = [
      additional_configuration
    ]

    # Ignoring provider normalization must never permit an out-of-band
    # subfeature enablement to pass unnoticed.
    postcondition {
      condition = alltrue([
        for configuration in self.additional_configuration :
        configuration.status == "DISABLED"
      ])

      error_message = "GuardDuty optional subconfigurations must remain disabled."
    }
  }
}
