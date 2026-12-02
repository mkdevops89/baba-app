# Phase 12: Security Monitoring and Incident Detection

Phase 12 adds centralized AWS security-event detection, alerting, operational
visibility, and repeatable validation to the Baba App development environment.

## Outcomes

- Reuses the existing multi-Region CloudTrail management trail.
- Monitors the CloudTrail CloudWatch Logs stream with eight metric filters.
- Creates eight corresponding CloudWatch alarms.
- Routes notifications through a dedicated KMS-encrypted SNS topic.
- Uses SNS signature version 2 and a confirmed email subscription.
- Provides a CloudWatch security operations dashboard.
- Validates deployed controls with a fail-closed Bash script.
- Grants the automation role Phase 12 least-privilege permissions.
- Stores the subscriber address as a protected GitHub Environment secret.

## Detection Coverage

| Detection | Purpose |
| --- | --- |
| Unauthorized API calls | Detects denied and unauthorized AWS API activity. |
| Root account usage | Detects direct root-account activity. |
| Console login without MFA | Detects console authentication without MFA. |
| IAM changes | Detects changes to IAM identities and policies. |
| CloudTrail changes | Detects attempts to alter or disable audit logging. |
| KMS key changes | Detects key disablement and deletion-schedule changes. |
| Network security changes | Detects security-group and network ACL changes. |
| S3 security changes | Detects bucket-policy, ACL, and public-access changes. |

## Architecture

CloudTrail sends management events to the existing encrypted CloudWatch Logs
group. Metric filters convert selected events into custom metrics in the
`BabaApp/Security` namespace. CloudWatch alarms evaluate those metrics and
publish state changes to the encrypted security-alert SNS topic.

The security operations dashboard displays the custom metrics and alarm states.
A confirmed email subscription provides the initial operator notification
channel. See [Architecture](docs/architecture.md) for the complete flow.

## Repository Structure

```text
12-security-monitoring/
|-- README.md
|-- docs/
|   |-- architecture.md
|   `-- validation.md
|-- runbooks/
|   `-- security-alarm-response.md
`-- scripts/
    `-- validate-security-monitoring.sh
```

The Terraform implementation is stored in
`03-terraform/modules/security-monitoring` and is wired into the development
environment.

## Local Validation

The validator uses the active AWS credential environment. If `AWS_PROFILE` is
unset and a local `baba-admin` profile exists, it selects that profile.

```bash
12-security-monitoring/scripts/validate-security-monitoring.sh
```

Require evidence from the controlled notification test:

```bash
REQUIRE_CONTROLLED_TEST_HISTORY=true \
12-security-monitoring/scripts/validate-security-monitoring.sh
```

## Notification Secret

The subscriber address is not committed. It is stored as the
`SECURITY_ALERT_EMAIL` secret in the protected `infrastructure-dev` GitHub
Environment. The infrastructure workflow maps it to
`TF_VAR_security_alert_email` for Terraform plan and apply jobs.

Local Terraform plans that manage the subscription must supply the same
variable. Omitting it causes the nullable default to represent an absent
subscription.

## Known Boundaries

- The phase monitors AWS management events recorded by CloudTrail.
- Application events remain within existing application and observability
  controls.
- Foundational GuardDuty is enabled in dev; optional protections are disabled.
- Security Hub and Microsoft Sentinel are deferred.
- Email is the initial notification channel.
- Alerts require human investigation; they do not automatically mutate
  infrastructure.
