# Phase 12 — Security Monitoring Development Checkpoint

## Status

- Checkpoint date: 2026-11-26
- Phase: 12 — Security Monitoring
- Status: In Progress / Temporarily Paused
- Branch: phase-12-security-monitoring
- Previous checkpoint commit: f598fa3

## Completed Work

- Investigated unauthorized AWS API call alarms.
- Identified CloudTrail KMS GenerateDataKey permission issue.
- Updated the CloudTrail IAM role policy with scoped KMS permissions.
- Applied and validated the audit permission remediation.
- Confirmed the unauthorized API calls alarm returned to OK.

## Work in Progress

- Security monitoring Terraform module.
- GuardDuty configuration.
- SNS security notification configuration.
- Security monitoring IAM permissions.
- Infrastructure lifecycle workflow integration.
- Security monitoring architecture documentation.
- Security alarm response runbooks.
- Security monitoring validation scripts.

## Outstanding Activities

- Complete Terraform configuration validation.
- Complete security monitoring IAM validation.
- Verify SNS subscription and notification delivery.
- Validate deployed security monitoring controls.
- Complete positive and negative security tests.
- Review Security Hub and Inspector integration plans.
- Complete Phase 12 documentation and validation evidence.
- Create pull request and merge completed Phase 12 into main.

## Reason for Pause

Development is temporarily paused to prioritize a seven-day
AI engineering portfolio initiative.

## Infrastructure Preservation

- Preserve Terraform backend and remote state.
- Preserve source code and development history.
- Preserve required IAM roles and policies.
- Preserve audit and encryption controls.
- Review billable runtime infrastructure before removal.
- Do not execute a blanket terraform destroy.

## Infrastructure Status

AWS inventory completed on November 26, 2026, in us-east-1.

The following runtime resources were not present:

- EKS clusters
- EC2 instances
- NAT Gateways
- Application and Network Load Balancers
- RDS database instances
- EBS volumes
- Elastic IP addresses

Terraform state confirms that the EKS runtime is absent.

The following infrastructure remains represented in Terraform state:

- VPC and networking foundation
- CloudTrail and audit logging
- IAM and automation policies
- ECR repositories
- KMS encryption keys
- CloudWatch security monitoring
- SNS security notifications
- GuardDuty and EventBridge integration

The GuardDuty detector is present in the AWS inventory.
Its operational status, enabled features, and recurring costs
require separate verification.

No additional runtime destruction is currently required.

Phase 12 remains in progress. Live control validation and
documentation reconciliation are outstanding.

## Resumption Procedure

1. Authenticate using the baba-admin AWS SSO profile.
2. Check out phase-12-security-monitoring.
3. Synchronize with the remote development branch.
4. Review Terraform state and deployed AWS resources.
5. Restore required runtime infrastructure.
6. Resume outstanding Phase 12 implementation.
7. Complete validation before merging into main.

Phase 12 must not be marked complete until all required
implementation and validation activities have passed.
