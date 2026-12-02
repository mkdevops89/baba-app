# -----------------------------------------------------------------------------
# VPC Foundation
# -----------------------------------------------------------------------------
# Creates the networking foundation used by all Baba App development workloads.
module "vpc" {
  source = "../../modules/vpc"

  project_name         = var.project_name
  environment          = var.environment
  phase                = "03"
  vpc_cidr             = var.vpc_cidr
  availability_zones   = var.availability_zones
  public_subnet_cidrs  = var.public_subnet_cidrs
  private_subnet_cidrs = var.private_subnet_cidrs
  enable_nat_gateway   = var.enable_eks
}

# -----------------------------------------------------------------------------
# Container Registries
# -----------------------------------------------------------------------------
# Creates secure ECR repositories for frontend and backend container images.
module "ecr" {
  source = "../../modules/ecr"

  project_name = var.project_name
  environment  = var.environment
  phase        = "03"
}

# -----------------------------------------------------------------------------
# Amazon EKS
# -----------------------------------------------------------------------------
# Creates the Kubernetes control plane and managed worker-node foundation.
# Worker nodes use the private subnets created by the VPC module.
#
# Public API access is restricted to explicitly approved administrator CIDRs,
# while private API access remains enabled for in-VPC communication.
# EKS is intentionally optional in development so the higher-cost runtime can
# be shut down without removing the long-lived VPC, ECR, KMS, and CI/CD
# foundation.
module "eks" {
  count = var.enable_eks ? 1 : 0

  source = "../../modules/eks"

  project_name                = var.project_name
  environment                 = var.environment
  phase                       = "04"
  private_subnet_ids          = module.vpc.private_subnet_ids
  cluster_public_access_cidrs = var.cluster_public_access_cidrs
  cluster_admin_principal_arn = var.eks_cluster_admin_principal_arn

  depends_on = [
    module.vpc
  ]
}

# -----------------------------------------------------------------------------
# Phase 09 - Workload Identity
# -----------------------------------------------------------------------------
# Create application-level IAM identity only while EKS is provisioned.
# The backend receives narrowly scoped Secrets Manager access through
# EKS Pod Identity rather than static AWS credentials.
module "workload_identity" {
  count = var.enable_eks ? 1 : 0

  source = "../../modules/workload-identity"

  project_name = var.project_name
  environment  = var.environment
  phase        = "09"
  cluster_name = module.eks[0].cluster_name

  # Wait for the EKS platform, including the Pod Identity Agent add-on,
  # before creating application workload identity associations.
  depends_on = [
    module.eks
  ]
}

#############################################
# Phase 09 — Human EKS Access
#
# Creates dedicated human IAM roles and maps
# them into namespace-scoped Kubernetes RBAC
# groups using EKS Access Entries.
#############################################

module "human_eks_access" {
  count = var.enable_eks ? 1 : 0

  source = "../../modules/human-eks-access"

  project_name = var.project_name
  environment  = var.environment
  phase        = "09"
  cluster_name = module.eks[0].cluster_name

  depends_on = [
    module.eks
  ]
}

# -----------------------------------------------------------------------------
# CI/CD IAM - GitHub Actions OIDC and ECR publishing
# -----------------------------------------------------------------------------

module "cicd_iam" {
  source = "../../modules/cicd-iam"

  project_name         = var.project_name
  environment          = var.environment
  phase                = "05"
  github_owner         = "mkdevops89"
  github_owner_id      = "251259091"
  github_repository    = "baba-app"
  github_repository_id = "1355057456"

  ecr_repository_arns = [
    module.ecr.backend_repository_arn,
    module.ecr.frontend_repository_arn
  ]
}

# -----------------------------------------------------------------------------
# Infrastructure Automation IAM
# -----------------------------------------------------------------------------
# Provides GitHub Actions with a dedicated OIDC-backed identity for controlled
# Terraform and EKS lifecycle operations.
#
# This role is intentionally separate from the CI/CD ECR publishing role so
# artifact publication does not automatically grant infrastructure privileges.
module "automation_iam" {
  source             = "../../modules/automation-iam"
  github_environment = "infrastructure-dev"

  project_name         = var.project_name
  environment          = var.environment
  phase                = "07"
  github_owner         = "mkdevops89"
  github_owner_id      = "251259091"
  github_repository    = "baba-app"
  github_repository_id = "1355057456"

  github_oidc_provider_arn = module.cicd_iam.github_oidc_provider_arn

  terraform_state_bucket_arn = "arn:aws:s3:::baba-app-dev-terraform-state-406312601212"
  terraform_state_key        = "environments/dev/terraform.tfstate"

  terraform_state_kms_key_arn = "arn:aws:kms:us-east-1:406312601212:key/6ebf8690-f47b-47d9-be76-8f76a9f70bc2"
}

# -----------------------------------------------------------------------------
# Phase 09 - Identity and privileged-access auditability
# -----------------------------------------------------------------------------
# CloudTrail remains active independently of the development EKS lifecycle so
# administrative and identity changes remain auditable even while the cluster
# is intentionally stopped/destroyed for cost control.
module "audit" {
  source = "../../modules/audit"

  project_name = var.project_name
  environment  = var.environment
  phase        = "09"
}

# -----------------------------------------------------------------------------
# Phase 10 - FinOps read-only access
# -----------------------------------------------------------------------------
# This role remains available while EKS is disabled so cost governance and
# reporting do not depend on the development cluster lifecycle.
module "finops_iam" {
  source = "../../modules/finops-iam"

  project_name = var.project_name
  environment  = var.environment
  phase        = "10"
}

# -----------------------------------------------------------------------------
# Phase 12 - Security Monitoring and Incident Detection
# -----------------------------------------------------------------------------
# Converts CloudTrail management activity into security metrics, alarms,
# encrypted notifications, and an operational security dashboard.
module "security_monitoring" {
  source = "../../modules/security-monitoring"

  project_name               = var.project_name
  environment                = var.environment
  phase                      = "12"
  cloudtrail_log_group_name  = module.audit.cloudtrail_log_group_name
  alert_email                = var.security_alert_email
  enable_guardduty           = var.enable_guardduty
  guardduty_enabled_features = var.guardduty_enabled_features
}
