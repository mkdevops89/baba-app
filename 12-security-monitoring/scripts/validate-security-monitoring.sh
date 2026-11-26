#!/usr/bin/env bash

set -euo pipefail

REGION="${AWS_REGION:-us-east-1}"

AWS_PROFILE_ARGUMENTS=()

if [[ -n "${AWS_PROFILE:-}" ]]; then
  AWS_PROFILE_ARGUMENTS=(
    --profile
    "${AWS_PROFILE}"
  )
elif aws configure list-profiles |
  grep -qx "baba-admin"
then
  export AWS_PROFILE="baba-admin"

  AWS_PROFILE_ARGUMENTS=(
    --profile
    "baba-admin"
  )
fi
TERRAFORM_DIRECTORY="${TERRAFORM_DIRECTORY:-03-terraform/environments/dev}"

PROJECT_PREFIX="baba-app-dev"
CLOUDTRAIL_LOG_GROUP="/aws/cloudtrail/${PROJECT_PREFIX}-management-audit"
DASHBOARD_NAME="${PROJECT_PREFIX}-security-operations"

FAILURES=0

pass() {
  printf 'PASS: %s\n' "$1"
}

fail() {
  printf 'FAIL: %s\n' "$1" >&2
  FAILURES=$((FAILURES + 1))
}

for command_name in aws jq terraform
do
  if command -v "${command_name}" >/dev/null 2>&1; then
    pass "required command is available: ${command_name}"
  else
    fail "required command is unavailable: ${command_name}"
  fi
done

if (( FAILURES > 0 )); then
  exit 1
fi

TOPIC_ARN="$(
  terraform \
    -chdir="${TERRAFORM_DIRECTORY}" \
    output \
    -raw \
    security_alert_topic_arn
)"

EXPECTED_DETECTIONS='[
  "cloudtrail-changes",
  "console-login-without-mfa",
  "iam-changes",
  "kms-key-changes",
  "network-security-changes",
  "root-account-usage",
  "s3-security-changes",
  "unauthorized-api-calls"
]'

METRIC_FILTERS="$(
  aws logs describe-metric-filters \
    "${AWS_PROFILE_ARGUMENTS[@]}" \
    --region "${REGION}" \
    --log-group-name "${CLOUDTRAIL_LOG_GROUP}" \
    --output json
)"

METRIC_FILTER_COUNT="$(
  jq '.metricFilters | length' <<<"${METRIC_FILTERS}"
)"

if [[ "${METRIC_FILTER_COUNT}" -eq 8 ]]; then
  pass "exactly eight CloudTrail metric filters are deployed"
else
  fail "expected eight metric filters; found ${METRIC_FILTER_COUNT}"
fi

while IFS= read -r detection_name
do
  filter_name="${PROJECT_PREFIX}-${detection_name}"

  if jq -e \
    --arg filter_name "${filter_name}" \
    'any(.metricFilters[]; .filterName == $filter_name)' \
    <<<"${METRIC_FILTERS}" \
    >/dev/null
  then
    pass "metric filter is present: ${filter_name}"
  else
    fail "metric filter is missing: ${filter_name}"
  fi
done < <(jq -r '.[]' <<<"${EXPECTED_DETECTIONS}")

ALARMS="$(
  aws cloudwatch describe-alarms \
    "${AWS_PROFILE_ARGUMENTS[@]}" \
    --region "${REGION}" \
    --alarm-name-prefix "${PROJECT_PREFIX}-" \
    --output json
)"

ALARM_COUNT="$(
  jq '.MetricAlarms | length' <<<"${ALARMS}"
)"

if [[ "${ALARM_COUNT}" -eq 8 ]]; then
  pass "exactly eight security alarms are deployed"
else
  fail "expected eight security alarms; found ${ALARM_COUNT}"
fi

while IFS= read -r detection_name
do
  alarm_name="${PROJECT_PREFIX}-${detection_name}"

  if jq -e \
    --arg alarm_name "${alarm_name}" \
    --arg topic_arn "${TOPIC_ARN}" \
    '
      any(
        .MetricAlarms[];
        .AlarmName == $alarm_name and
        .ActionsEnabled == true and
        (.AlarmActions | index($topic_arn)) != null
      )
    ' \
    <<<"${ALARMS}" \
    >/dev/null
  then
    pass "alarm is enabled and connected to SNS: ${alarm_name}"
  else
    fail "alarm is missing, disabled, or disconnected: ${alarm_name}"
  fi
done < <(jq -r '.[]' <<<"${EXPECTED_DETECTIONS}")

ALARMING_COUNT="$(
  jq '
    [
      .MetricAlarms[] |
      select(.StateValue == "ALARM")
    ] |
    length
  ' <<<"${ALARMS}"
)"

if [[ "${ALARMING_COUNT}" -eq 0 ]]; then
  pass "no security alarms are currently in ALARM state"
else
  fail "${ALARMING_COUNT} security alarms currently require investigation"
fi

DASHBOARD_COUNT="$(
  aws cloudwatch list-dashboards \
    "${AWS_PROFILE_ARGUMENTS[@]}" \
    --region "${REGION}" \
    --dashboard-name-prefix "${DASHBOARD_NAME}" \
    --query 'length(DashboardEntries[?DashboardName == `baba-app-dev-security-operations`])' \
    --output text
)"

if [[ "${DASHBOARD_COUNT}" -eq 1 ]]; then
  pass "security operations dashboard is deployed"
else
  fail "security operations dashboard is missing or duplicated"
fi

TOPIC_ATTRIBUTES="$(
  aws sns get-topic-attributes \
    "${AWS_PROFILE_ARGUMENTS[@]}" \
    --region "${REGION}" \
    --topic-arn "${TOPIC_ARN}" \
    --output json
)"

KMS_KEY_ID="$(
  jq -r '.Attributes.KmsMasterKeyId // ""' \
    <<<"${TOPIC_ATTRIBUTES}"
)"

if [[ -n "${KMS_KEY_ID}" ]]; then
  pass "security alert topic is encrypted with KMS"
else
  fail "security alert topic is not encrypted with KMS"
fi

SIGNATURE_VERSION="$(
  jq -r '.Attributes.SignatureVersion // ""' \
    <<<"${TOPIC_ATTRIBUTES}"
)"

if [[ "${SIGNATURE_VERSION}" == "2" ]]; then
  pass "security alert topic uses SNS signature version 2"
else
  fail "security alert topic does not use SNS signature version 2"
fi

TOPIC_POLICY="$(
  jq -r '.Attributes.Policy // "{}"' \
    <<<"${TOPIC_ATTRIBUTES}"
)"

if jq -e '
  any(
    (.Statement // [])[];
    .Principal.Service? == "cloudwatch.amazonaws.com" and
    (
      [.Action] |
      flatten |
      index("SNS:Publish")
    ) != null
  )
' <<<"${TOPIC_POLICY}" >/dev/null
then
  pass "topic policy authorizes CloudWatch alarm publication"
else
  fail "topic policy does not authorize CloudWatch alarm publication"
fi

CONFIRMED_SUBSCRIPTIONS="$(
  aws sns list-subscriptions-by-topic \
    "${AWS_PROFILE_ARGUMENTS[@]}" \
    --region "${REGION}" \
    --topic-arn "${TOPIC_ARN}" \
    --query \
    'length(Subscriptions[?SubscriptionArn != `PendingConfirmation`])' \
    --output text
)"

if [[ "${CONFIRMED_SUBSCRIPTIONS}" -ge 1 ]]; then
  pass "at least one alert subscription is confirmed"
else
  fail "no confirmed alert subscription is available"
fi

if [[ "${REQUIRE_CONTROLLED_TEST_HISTORY:-false}" == "true" ]]; then
  ACTION_HISTORY="$(
    aws cloudwatch describe-alarm-history \
      "${AWS_PROFILE_ARGUMENTS[@]}" \
      --region "${REGION}" \
      --alarm-name "${PROJECT_PREFIX}-unauthorized-api-calls" \
      --history-item-type Action \
      --max-records 20 \
      --output json
  )"

  if jq -e \
    --arg topic_arn "${TOPIC_ARN}" \
    '
      any(
        .AlarmHistoryItems[];
        .HistorySummary ==
          ("Successfully executed action " + $topic_arn)
      )
    ' \
    <<<"${ACTION_HISTORY}" \
    >/dev/null
  then
    pass "controlled alarm test successfully invoked the SNS topic"
  else
    fail "no successful controlled alarm action was found"
  fi
else
  pass "controlled alarm history check was not required"
fi

# -------------------------------------------------------------------------
# GuardDuty foundational threat detection
# -------------------------------------------------------------------------
GUARDDUTY_DETECTOR_ID="$(
  terraform \
    -chdir="${TERRAFORM_DIRECTORY}" \
    output \
    -raw \
    guardduty_detector_id
)"

if [[ -n "${GUARDDUTY_DETECTOR_ID}" &&
      "${GUARDDUTY_DETECTOR_ID}" != "null" ]]
then
  pass "GuardDuty detector is present"
else
  fail "GuardDuty detector output is missing"
fi

GUARDDUTY_DETAILS="$(
  aws guardduty get-detector \
    "${AWS_PROFILE_ARGUMENTS[@]}" \
    --region "${REGION}" \
    --detector-id "${GUARDDUTY_DETECTOR_ID}" \
    --output json
)"

GUARDDUTY_STATUS="$(
  jq -r '.Status // "UNKNOWN"' \
    <<<"${GUARDDUTY_DETAILS}"
)"

if [[ "${GUARDDUTY_STATUS}" == "ENABLED" ]]; then
  pass "GuardDuty foundational threat detection is enabled"
else
  fail "GuardDuty detector status is ${GUARDDUTY_STATUS}"
fi

EXPECTED_FOUNDATIONAL_FEATURES='[
  "CLOUD_TRAIL",
  "DNS_LOGS",
  "FLOW_LOGS"
]'

while IFS= read -r feature_name
do
  if jq -e \
    --arg feature_name "${feature_name}" \
    '
      any(
        .Features[];
        .Name == $feature_name and
        .Status == "ENABLED"
      )
    ' \
    <<<"${GUARDDUTY_DETAILS}" \
    >/dev/null
  then
    pass "GuardDuty foundational source is enabled: ${feature_name}"
  else
    fail "GuardDuty foundational source is not enabled: ${feature_name}"
  fi
done < <(
  jq -r '.[]' \
    <<<"${EXPECTED_FOUNDATIONAL_FEATURES}"
)

OPTIONAL_GUARDDUTY_FEATURES_ENABLED="$(
  jq '
    [
      .Features[] |
      select(
        .Name != "CLOUD_TRAIL" and
        .Name != "DNS_LOGS" and
        .Name != "FLOW_LOGS" and
        .Status != "DISABLED"
      )
    ] |
    length
  ' <<<"${GUARDDUTY_DETAILS}"
)"

if [[ "${OPTIONAL_GUARDDUTY_FEATURES_ENABLED}" -eq 0 ]]; then
  pass "all optional GuardDuty protection plans are disabled"
else
  fail "${OPTIONAL_GUARDDUTY_FEATURES_ENABLED} optional GuardDuty plans are enabled"
fi

ENABLED_GUARDDUTY_SUBCONFIGURATIONS="$(
  jq '
    [
      .Features[] |
      (.AdditionalConfiguration // [])[] |
      select(.Status != "DISABLED")
    ] |
    length
  ' <<<"${GUARDDUTY_DETAILS}"
)"

if [[ "${ENABLED_GUARDDUTY_SUBCONFIGURATIONS}" -eq 0 ]]; then
  pass "all GuardDuty optional subconfigurations are disabled"
else
  fail "${ENABLED_GUARDDUTY_SUBCONFIGURATIONS} GuardDuty subconfigurations are enabled"
fi

GUARDDUTY_RULE_NAME="${PROJECT_PREFIX}-guardduty-findings"

GUARDDUTY_RULE="$(
  aws events describe-rule \
    "${AWS_PROFILE_ARGUMENTS[@]}" \
    --region "${REGION}" \
    --name "${GUARDDUTY_RULE_NAME}" \
    --output json
)"

if jq -e '
  .State == "ENABLED" and
  (
    .EventPattern |
    fromjson |
    ."detail-type" |
    index("GuardDuty Finding")
  ) != null
' <<<"${GUARDDUTY_RULE}" >/dev/null
then
  pass "GuardDuty EventBridge finding rule is enabled"
else
  fail "GuardDuty EventBridge finding rule is missing or disabled"
fi

GUARDDUTY_TARGETS="$(
  aws events list-targets-by-rule \
    "${AWS_PROFILE_ARGUMENTS[@]}" \
    --region "${REGION}" \
    --rule "${GUARDDUTY_RULE_NAME}" \
    --output json
)"

if jq -e \
  --arg topic_arn "${TOPIC_ARN}" \
  '
    any(
      .Targets[];
      .Arn == $topic_arn and
      .Id == "EncryptedSecurityAlertTopic"
    )
  ' \
  <<<"${GUARDDUTY_TARGETS}" \
  >/dev/null
then
  pass "GuardDuty findings are routed to the encrypted SNS topic"
else
  fail "GuardDuty EventBridge target is missing or incorrect"
fi

if jq -e '
  any(
    (.Statement // [])[];
    .Principal.Service? == "events.amazonaws.com" and
    (
      [.Action] |
      flatten |
      index("SNS:Publish")
    ) != null
  )
' <<<"${TOPIC_POLICY}" >/dev/null
then
  pass "topic policy authorizes EventBridge publication"
else
  fail "topic policy does not authorize EventBridge publication"
fi

AWS_ACCOUNT_ID="$(
  aws sts get-caller-identity \
    "${AWS_PROFILE_ARGUMENTS[@]}" \
    --query Account \
    --output text
)"

GUARDDUTY_TRIAL_STATUS="$(
  aws guardduty get-remaining-free-trial-days \
    "${AWS_PROFILE_ARGUMENTS[@]}" \
    --region "${REGION}" \
    --detector-id "${GUARDDUTY_DETECTOR_ID}" \
    --account-ids "${AWS_ACCOUNT_ID}" \
    --output json
)"

GUARDDUTY_TRIAL_DAYS="$(
  jq '
    [
      .Accounts[0].Features[] |
      select(
        .Name == "CLOUD_TRAIL" or
        .Name == "DNS_LOGS" or
        .Name == "FLOW_LOGS"
      ) |
      .FreeTrialDaysRemaining
    ] |
    min // 0
  ' <<<"${GUARDDUTY_TRIAL_STATUS}"
)"

pass "GuardDuty foundational free-trial days remaining: ${GUARDDUTY_TRIAL_DAYS}"

if [[ "${REQUIRE_GUARDDUTY_SAMPLE_HISTORY:-false}" == "true" ]]; then
  SAMPLE_FINDING_TYPE="UnauthorizedAccess:IAMUser/MaliciousIPCaller"

  SAMPLE_FINDING_ID="$(
    aws guardduty list-findings \
      "${AWS_PROFILE_ARGUMENTS[@]}" \
      --region "${REGION}" \
      --detector-id "${GUARDDUTY_DETECTOR_ID}" \
      --finding-criteria "$(
        jq -cn \
          --arg finding_type "${SAMPLE_FINDING_TYPE}" \
          '{
            Criterion: {
              type: {
                Eq: [$finding_type]
              },
              "service.archived": {
                Eq: ["true"]
              }
            }
          }'
      )" \
      --query 'FindingIds[0]' \
      --output text
  )"

  if [[ -n "${SAMPLE_FINDING_ID}" &&
        "${SAMPLE_FINDING_ID}" != "None" ]]
  then
    SAMPLE_FINDING="$(
      aws guardduty get-findings \
        "${AWS_PROFILE_ARGUMENTS[@]}" \
        --region "${REGION}" \
        --detector-id "${GUARDDUTY_DETECTOR_ID}" \
        --finding-ids "${SAMPLE_FINDING_ID}" \
        --output json
    )"

    if jq -e \
      --arg finding_type "${SAMPLE_FINDING_TYPE}" \
      '
        .Findings[0].Type == $finding_type and
        .Findings[0].Severity >= 4
      ' \
      <<<"${SAMPLE_FINDING}" \
      >/dev/null
    then
      pass "archived GuardDuty sample finding evidence is present"
    else
      fail "GuardDuty sample finding evidence is invalid"
    fi
  else
    fail "archived GuardDuty sample finding evidence was not found"
  fi
else
  pass "GuardDuty sample-finding history check was not required"
fi

printf '\nSecurity monitoring validation summary\n'
printf '  Metric filters: %s\n' "${METRIC_FILTER_COUNT}"
printf '  Metric alarms: %s\n' "${ALARM_COUNT}"
printf '  Confirmed subscriptions: %s\n' "${CONFIRMED_SUBSCRIPTIONS}"
printf '  GuardDuty status: %s\n' "${GUARDDUTY_STATUS}"
printf '  GuardDuty trial days: %s\n' "${GUARDDUTY_TRIAL_DAYS}"
printf '  Failures: %s\n' "${FAILURES}"

if (( FAILURES > 0 )); then
  printf 'FAIL: security monitoring validation failed\n' >&2
  exit 1
fi

printf 'PASS: security monitoring validation completed successfully\n'
