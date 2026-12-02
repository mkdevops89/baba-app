# Security Alarm Response Runbook

## Purpose

This runbook defines the human-controlled response to Phase 12 CloudWatch
security alarms. It supports consistent triage without authorizing automatic or
destructive remediation.

## Initial Response

1. Record the alarm name, time, AWS Region, and state-change reason.
2. Confirm the message originated from the Baba App security-alert SNS topic.
3. Open the `baba-app-dev-security-operations` CloudWatch dashboard.
4. Review the alarm history and the corresponding CloudTrail events.
5. Identify the principal, source address, event name, target resource, and
   result.
6. Determine whether the activity was expected, unauthorized, or inconclusive.
7. Preserve relevant CloudTrail evidence before making changes.
8. Escalate or remediate according to the decision table below.

## Alarm History

```bash
aws cloudwatch describe-alarm-history \
  --profile baba-admin \
  --region us-east-1 \
  --alarm-name "ALARM_NAME" \
  --max-records 20 \
  --output table
```

## CloudTrail Investigation

Use the event name or username from the alert when available:

```bash
aws cloudtrail lookup-events \
  --profile baba-admin \
  --region us-east-1 \
  --lookup-attributes \
  AttributeKey=EventName,AttributeValue="EVENT_NAME" \
  --max-results 20 \
  --output json
```

Do not place account IDs, email addresses, credentials, tokens, or complete
CloudTrail records in public issues or pull requests.

## Response Decision Table

| Alarm | Primary questions | Initial action |
| --- | --- | --- |
| Unauthorized API calls | Which principal was denied? Was the action expected? | Review IAM permissions and recent automation activity. |
| Root account usage | Was root access explicitly authorized? Was MFA used? | Treat unexplained usage as high priority and preserve evidence. |
| Console login without MFA | Which identity logged in and why was MFA absent? | Verify the identity and require MFA before continued access. |
| IAM changes | Who changed which identity, trust policy, or permission? | Compare against approved infrastructure or access changes. |
| CloudTrail changes | Was audit logging modified or interrupted? | Verify trail status and restore logging through approved Terraform. |
| KMS key changes | Was a key disabled or scheduled for deletion? | Identify affected services and cancel unauthorized deletion schedules. |
| Network security changes | Did exposure or routing change? | Compare rules against Terraform and assess external reachability. |
| S3 security changes | Did policy, ACL, or public-access posture change? | Check effective public access and restore approved controls. |

## Severity Guidance

### High priority

- unexplained root-account activity;
- CloudTrail logging disabled or deleted;
- critical KMS key disabled or scheduled for deletion;
- public exposure of sensitive storage; or
- unauthorized administrative IAM changes.

### Medium priority

- repeated access-denied activity from an unknown principal;
- unexpected network-rule changes without confirmed exposure; or
- console access without MFA by a recognized identity.

### Informational or expected

- approved Terraform changes matching a reviewed plan;
- controlled Phase 12 notification testing; or
- documented administrative maintenance.

Expected activity still requires sufficient evidence to explain why it was
authorized.

## Containment Guardrails

- Do not delete identities, keys, trails, buckets, or log groups during initial
  triage.
- Do not rotate credentials until evidence and affected dependencies are
  understood.
- Do not edit Terraform-managed resources manually unless emergency authority
  has been invoked.
- Prefer reversible controls such as session revocation, temporary policy
  restriction, or cancellation of a key deletion schedule.
- Use the existing break-glass process for emergency privileged access.

## Closure Criteria

An alert may be closed when the activity is attributed, scope is understood,
required remediation is complete, monitoring has returned to a healthy state,
and evidence plus follow-up actions are recorded without sensitive data.

Run the deployed-control validator after remediation:

```bash
12-security-monitoring/scripts/validate-security-monitoring.sh
```
