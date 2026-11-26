variable "project_name" {
  description = "Project name."
  type        = string
}

variable "environment" {
  description = "Deployment environment."
  type        = string
}

variable "phase" {
  description = "Portfolio phase that owns the monitoring resources."
  type        = string
}

variable "cloudtrail_log_group_name" {
  description = "CloudWatch Logs group receiving CloudTrail management events."
  type        = string
}

variable "alert_email" {
  description = "Optional email address subscribed to security notifications."
  type        = string
  default     = null
  nullable    = true
  sensitive   = true
}

variable "enable_guardduty" {
  description = "Whether to enable the regional GuardDuty detector and finding notifications."
  type        = bool
  default     = false
}

variable "guardduty_enabled_features" {
  description = "Optional GuardDuty protection plans to enable. Empty retains foundational threat detection only."
  type        = set(string)
  default     = []

  validation {
    condition = alltrue([
      for feature in var.guardduty_enabled_features :
      contains([
        "S3_DATA_EVENTS",
        "EKS_AUDIT_LOGS",
        "EBS_MALWARE_PROTECTION",
        "RDS_LOGIN_EVENTS",
        "LAMBDA_NETWORK_LOGS",
        "RUNTIME_MONITORING",
        "AI_PROTECTION",
        "AI_ANALYST"
      ], feature)
    ])

    error_message = "guardduty_enabled_features contains an unsupported protection plan."
  }
}
