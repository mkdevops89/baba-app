# Phase 12 Validation

## Validation Date

October 18, 2026

## Result Summary

| Control | Result |
| --- | --- |
| Terraform formatting and validation | PASS |
| Terraform convergence | PASS: no infrastructure changes remained. |
| CloudTrail metric filters | PASS: 8 of 8 deployed. |
| CloudWatch security alarms | PASS: 8 of 8 deployed and connected to SNS. |
| Security dashboard | PASS: one dashboard deployed. |
| SNS encryption | PASS: customer-managed KMS encryption enabled. |
| SNS message signing | PASS: signature version 2 enabled. |
| Topic publication policy | PASS: CloudWatch publication authorized with source restrictions. |
| Alert subscriber | PASS: one confirmed email subscription. |
| Controlled alarm action | PASS: CloudWatch successfully invoked SNS. |
| End-to-end email delivery | PASS: the operator received the test notification. |
| Deployed-control validator | PASS: zero validation failures. |

## Infrastructure Validation

The final recovery apply created the missing SNS topic policy, eight CloudWatch
alarms, and security operations dashboard. The apply completed with ten
additions, no modifications, and no destruction.

A subsequent Terraform plan returned `No changes`, confirming that the remote
development environment matched the configuration.

## Deployed Controls

The development environment contains:

- eight CloudTrail metric filters;
- eight CloudWatch metric alarms;
- one CloudWatch security operations dashboard;
- one KMS-encrypted SNS alert topic;
- one confirmed email subscription;
- one dedicated security-alert KMS key and alias;
- one restricted SNS topic policy; and
- one Phase 12 automation policy attached to the infrastructure role.

## Controlled Notification Test

The unauthorized-API-calls alarm was temporarily moved to `ALARM` using the
CloudWatch testing API. CloudWatch recorded successful execution of the SNS
action, and the confirmed subscriber received the email notification. The alarm
was then returned to `OK`.

This test validated alarm-to-topic and topic-to-recipient delivery without
generating a real incident or changing application infrastructure.

## Automated Validation

The deployed-control validator checks resource counts, expected names,
alarm-to-topic connections, current alarm state, dashboard availability, KMS
encryption, SNS signature version, topic publication permission, confirmed
subscriptions, and optional controlled-test history.

```bash
REQUIRE_CONTROLLED_TEST_HISTORY=true \
12-security-monitoring/scripts/validate-security-monitoring.sh
```

The October 18 execution completed with:

```text
Metric filters: 8
Metric alarms: 8
Confirmed subscriptions: 1
Failures: 0
```

## Workflow Validation

The protected `infrastructure-dev` GitHub Environment contains the
`SECURITY_ALERT_EMAIL` secret. The infrastructure plan and apply jobs map the
secret to `TF_VAR_security_alert_email` without committing the subscriber
address.

The infrastructure workflow runs the deployed-control validator after applying
the reviewed binary Terraform plan. The validator supports both local named
profiles and GitHub OIDC credential environment variables.

## Privacy and Evidence Handling

Documentation and validation output exclude the subscriber address, AWS account
ID, and complete CloudTrail event records. Terraform state remains protected by
the existing remote-state security controls and contains the provider-managed
subscription attributes required for lifecycle management.

## Deferred Capabilities

Amazon GuardDuty and AWS Security Hub were evaluated but not enabled in the
initial baseline. Security Hub's estimated recurring cost was material relative
to the development account's monthly portfolio budget. These services remain
future risk-and-cost decisions rather than claimed controls.

Chat, paging, ticketing, automated enrichment, and automated containment are
also deferred. Phase 12 intentionally retains human approval for response
actions.
