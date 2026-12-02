output "vpc_id" {
  description = "ID of the Baba App development VPC"
  value       = module.vpc.vpc_id
}

output "vpc_cidr" {
  description = "CIDR block of the Baba App development VPC"
  value       = module.vpc.vpc_cidr
}

output "public_subnet_ids" {
  description = "Public subnet IDs"
  value       = module.vpc.public_subnet_ids
}

output "private_subnet_ids" {
  description = "Private subnet IDs"
  value       = module.vpc.private_subnet_ids
}

output "internet_gateway_id" {
  description = "Internet Gateway ID"
  value       = module.vpc.internet_gateway_id
}

output "public_route_table_id" {
  description = "Public route table ID"
  value       = module.vpc.public_route_table_id
}

output "private_route_table_id" {
  description = "Private route table ID"
  value       = module.vpc.private_route_table_id
}

output "nat_gateway_id" {
  description = "NAT Gateway ID"
  value       = module.vpc.nat_gateway_id
}

output "nat_eip" {
  description = "Elastic IP address of the NAT Gateway"
  value       = module.vpc.nat_eip
}

output "frontend_ecr_repository_url" {
  description = "Frontend ECR repository URL"
  value       = module.ecr.frontend_repository_url
}

output "backend_ecr_repository_url" {
  description = "Backend ECR repository URL"
  value       = module.ecr.backend_repository_url
}

output "frontend_ecr_repository_arn" {
  description = "Frontend ECR repository ARN"
  value       = module.ecr.frontend_repository_arn
}

output "backend_ecr_repository_arn" {
  description = "Backend ECR repository ARN"
  value       = module.ecr.backend_repository_arn
}

# -----------------------------------------------------------------------------
# EKS outputs
# -----------------------------------------------------------------------------
# When EKS is disabled, these outputs return null instead of failing because the
# module has zero instances.
output "eks_cluster_name" {
  description = "Name of the Baba App EKS cluster when EKS is enabled."
  value       = var.enable_eks ? module.eks[0].cluster_name : null
}

output "eks_cluster_endpoint" {
  description = "Endpoint of the Baba App EKS cluster when EKS is enabled."
  value       = var.enable_eks ? module.eks[0].cluster_endpoint : null
}

output "eks_node_group_name" {
  description = "Name of the Baba App EKS managed node group when EKS is enabled."
  value       = var.enable_eks ? module.eks[0].node_group_name : null
}

# -----------------------------------------------------------------------------
# CI/CD IAM outputs
# -----------------------------------------------------------------------------

output "github_actions_cicd_role_arn" {
  description = "IAM role ARN used by GitHub Actions through OIDC."
  value       = module.cicd_iam.github_actions_role_arn
}

output "github_oidc_provider_arn" {
  description = "GitHub Actions OIDC provider ARN."
  value       = module.cicd_iam.github_oidc_provider_arn
}

output "github_actions_infrastructure_role_arn" {
  description = "IAM role ARN used by GitHub Actions for controlled infrastructure lifecycle operations."
  value       = module.automation_iam.github_actions_infrastructure_role_arn
}

# -----------------------------------------------------------------------------
# Phase 10 FinOps outputs
# -----------------------------------------------------------------------------

output "finops_readonly_role_arn" {
  description = "ARN of the dedicated FinOps read-only IAM role."
  value       = module.finops_iam.finops_readonly_role_arn
}

# -----------------------------------------------------------------------------
# Phase 12 Security Monitoring outputs
# -----------------------------------------------------------------------------

output "cloudtrail_log_group_name" {
  description = "Name of the CloudTrail security monitoring log group."
  value       = module.audit.cloudtrail_log_group_name
}

output "cloudtrail_log_group_arn" {
  description = "ARN of the CloudTrail security monitoring log group."
  value       = module.audit.cloudtrail_log_group_arn
}

output "security_alert_topic_arn" {
  description = "ARN of the Phase 12 encrypted security alert SNS topic."
  value       = module.security_monitoring.security_alert_topic_arn
}

output "security_alert_topic_name" {
  description = "Name of the Phase 12 security alert SNS topic."
  value       = module.security_monitoring.security_alert_topic_name
}

output "security_dashboard_name" {
  description = "Name of the Phase 12 CloudWatch security dashboard."
  value       = module.security_monitoring.security_dashboard_name
}

output "security_alarm_arns" {
  description = "ARNs of the Phase 12 CloudTrail security alarms."
  value       = module.security_monitoring.security_alarm_arns
}

output "security_alert_kms_key_arn" {
  description = "ARN of the KMS key protecting Phase 12 security notifications."
  value       = module.security_monitoring.security_alert_kms_key_arn
}

output "guardduty_detector_id" {
  description = "GuardDuty detector ID, or null when GuardDuty is disabled."
  value       = module.security_monitoring.guardduty_detector_id
}

output "guardduty_event_rule_arn" {
  description = "ARN of the GuardDuty finding notification rule."
  value       = module.security_monitoring.guardduty_event_rule_arn
}
