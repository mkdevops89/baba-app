# Phase 12 Security Monitoring Architecture

## Purpose

The architecture turns existing CloudTrail management-event telemetry into
actionable detections while preserving least privilege, encryption,
auditability, and human-controlled incident response.

## Detection Flow

```mermaid
flowchart TD
    A[CloudTrail management events] --> B[Encrypted CloudWatch log group]
    B --> C[Eight metric filters]
    C --> D[BabaApp/Security metrics]
    D --> E[Eight CloudWatch alarms]
    E --> F[Encrypted SNS alert topic]
    F --> G[Confirmed email subscriber]
    D --> H[Security operations dashboard]
    E --> H
```

## Automation Flow

```mermaid
flowchart TD
    A[GitHub infrastructure workflow] --> B[Protected infrastructure-dev environment]
    B --> C[GitHub OIDC authentication]
    C --> D[Infrastructure automation role]
    D --> E[Terraform plan and apply]
    E --> F[Security monitoring module]
    F --> G[Deployed-control validator]
```

## Components

| Component | Responsibility |
| --- | --- |
| CloudTrail | Records multi-Region AWS management events and global service events. |
| CloudWatch Logs | Retains the management-event stream for 365 days. |
| Metric filters | Convert security-relevant events into custom metrics. |
| CloudWatch alarms | Evaluate each security metric over a five-minute period. |
| SNS topic | Provides the central notification fan-out point. |
| KMS key | Encrypts the alert topic with automatic rotation enabled. |
| Email subscription | Delivers alerts to the confirmed operator channel. |
| Dashboard | Presents security metrics and alarm state in one view. |
| Validation script | Confirms that deployed controls remain connected. |

## Trust Boundaries

### AWS audit boundary

CloudTrail is the authoritative source for AWS management-event detections. The
trail delivers events to a dedicated CloudWatch Logs group through its existing
service role and encryption controls.

### Detection boundary

Metric filters operate only on the CloudTrail log group. Their output uses the
dedicated `BabaApp/Security` namespace so security metrics remain separate from
application and infrastructure performance metrics.

### Notification boundary

CloudWatch alarms may publish only to the Phase 12 SNS topic. The topic policy
restricts service publication through source-account and source-ARN conditions.
The topic uses a dedicated customer-managed KMS key and SNS signature version 2.

### Automation boundary

GitHub Actions assumes the infrastructure automation role through OIDC. A
separate Phase 12 managed policy grants the CloudWatch, Logs, SNS, and KMS
permissions needed to manage and validate these resources.

The alert address is stored in the protected `infrastructure-dev` GitHub
Environment and is exposed to Terraform only as
`TF_VAR_security_alert_email`.

### Response boundary

Alerts notify an operator but do not automatically remediate, quarantine,
delete, or modify infrastructure. Potentially destructive response actions
require investigation and explicit human authorization.

## Detection Model

Each detection consists of a CloudWatch Logs filter pattern, a custom metric,
a metric alarm, an encrypted SNS action, and dashboard visibility. Alarms
trigger when the metric sum is at least one during the configured five-minute
evaluation period. Missing data is treated as non-breaching.

## Failure Behavior

A missing subscriber, alarm, metric filter, dashboard, encryption key, or
CloudWatch publication permission causes the deployed-control validator to
fail. The infrastructure workflow runs the validator after Terraform apply so
resource creation alone is not treated as proof of an operational monitoring
chain.

## Cost Boundary

The baseline favors existing CloudTrail and CloudWatch telemetry plus a small
number of custom metrics and alarms. Foundational GuardDuty findings at severity
4 or above route through EventBridge to the encrypted SNS topic. Optional
GuardDuty protections, Security Hub, and Sentinel are not enabled.
