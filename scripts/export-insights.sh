#!/usr/bin/env bash
# Export AI/ML evidence for the last incident into docs/insights/<timestamp>/:
#   - DevOps Guru reactive insights with their anomalies and recommendations (if enabled)
#   - CloudWatch alarm history for the self-heal, escalation and anomaly-detection alarms
#   - insight-summary.md: correlated timeline of anomalies, self-heal actions and the probable root cause
# Usage: ./scripts/export-insights.sh [project-name] [hours-back]
set -euo pipefail

project="${1:-techstream}"
hours="${2:-24}"
region="${AWS_REGION:-us-east-1}"
out="docs/insights/$(date -u +%Y%m%dT%H%M%SZ)"
start="$(date -u -d "-${hours} hours" +%Y-%m-%dT%H:%M:%SZ)"
end="$(date -u +%Y-%m-%dT%H:%M:%SZ)"
alarms=("${project}-target-5xx-anomaly" "${project}-latency-anomaly" \
        "${project}-error-rate-self-heal" "${project}-error-rate-escalation")
mkdir -p "$out"

aws_() { aws --region "$region" --output json "$@"; }
aws_text() { aws --region "$region" --output text "$@"; }

signal() {
  case "$1" in
    *target-5xx-anomaly)  echo "Errors: target 5xx count left its expected band (ML anomaly detection)" ;;
    *latency-anomaly)     echo "Latency: p90 response time left its expected band (ML anomaly detection)" ;;
    *error-rate-self-heal) echo "Errors: Error Rate crossed the incident threshold" ;;
    *error-rate-escalation) echo "Escalation: Error Rate stayed high, on-call engineer paged" ;;
    "self-heal Lambda")    echo "Remediation" ;;
  esac
}

echo "Exporting DevOps Guru insights since ${start} ..."
filter="{\"Any\":{\"Type\":\"REACTIVE\",\"StartTimeRange\":{\"FromTime\":\"${start}\",\"ToTime\":\"${end}\"}}}"
guru_insights=""
if aws_ devops-guru list-insights --status-filter "$filter" > "$out/insights.json" 2> "$out/devops-guru-error.txt"; then
  rm -f "$out/devops-guru-error.txt"
  guru_insights="$(aws_text devops-guru list-insights --status-filter "$filter" \
    --query 'ReactiveInsights[].[Id,Severity,Name]')"
  while IFS=$'\t' read -r id _ _; do
    [[ -z "$id" ]] && continue
    aws_ devops-guru describe-insight --id "$id" > "$out/insight-${id}.json"
    aws_ devops-guru list-anomalies-for-insight --insight-id "$id" > "$out/anomalies-${id}.json"
    aws_ devops-guru list-recommendations --insight-id "$id" > "$out/recommendations-${id}.json"
  done <<< "$guru_insights"
else
  echo "DevOps Guru unavailable (see $out/devops-guru-error.txt); exporting CloudWatch evidence only."
fi

echo "Exporting CloudWatch alarm history ..."
timeline=""
for alarm in "${alarms[@]}"; do
  aws_ cloudwatch describe-alarm-history --alarm-name "$alarm" \
    --history-item-type StateUpdate --start-date "$start" --end-date "$end" \
    > "$out/alarm-history-${alarm}.json"
  while IFS=$'\t' read -r ts name summary; do
    [[ -z "$ts" ]] && continue
    timeline+="${ts:0:19}"$'\t'"${name}"$'\t'"${summary}"$'\n'
  done < <(aws_text cloudwatch describe-alarm-history --alarm-name "$alarm" \
    --history-item-type StateUpdate --start-date "$start" --end-date "$end" \
    --query 'AlarmHistoryItems[].[Timestamp,AlarmName,HistorySummary]')
done

echo "Exporting self-heal Lambda log events ..."
aws_ logs filter-log-events --log-group-name "/aws/lambda/${project}-self-heal" \
  --start-time "$(date -u -d "$start" +%s)000" --filter-pattern '"self-heal actions"' \
  > "$out/self-heal-actions.json"
while read -r ms; do
  [[ -z "$ms" || "$ms" == "None" ]] && continue
  timeline+="$(date -u -d "@$((ms / 1000))" +%Y-%m-%dT%H:%M:%S)"$'\t'"self-heal Lambda"$'\t'"Restarted app.service and scaled the ASG out"$'\n'
done < <(aws_text logs filter-log-events --log-group-name "/aws/lambda/${project}-self-heal" \
  --start-time "$(date -u -d "$start" +%s)000" --filter-pattern '"self-heal actions"' \
  --query 'events[].timestamp' | tr '\t' '\n')

timeline="$(printf '%s' "$timeline" | sort)"
first_alarm="$(grep -m1 'to ALARM' <<< "$timeline" | cut -f2 || true)"
recovered="$(grep "${project}-error-rate-self-heal" <<< "$timeline" | grep 'to OK' | tail -1 | cut -f1 || true)"

case "$first_alarm" in
  *target-5xx-anomaly|*error-rate-*)
    cause="The application started returning HTTP 5xx before any latency anomaly, which points to an application fault (for example the injected error mode) rather than capacity." ;;
  *latency-anomaly)
    cause="Latency degraded before errors appeared, which is consistent with resource saturation. Check CPUUtilization on the Golden Signals dashboard for the same window (for example the injected CPU burn)." ;;
  *)
    cause="No alarm entered ALARM in this window, so there was no incident to correlate." ;;
esac
[[ -n "$recovered" ]] && cause+=" The Error Rate recovered after the self-heal restart, which confirms the fault lived in the app process."

{
  echo "# Incident insight: ${project}"
  echo
  echo "Window: ${start} to ${end} (UTC), region ${region}."
  echo
  echo "## Probable root cause"
  echo
  echo "$cause"
  echo
  echo "- First signal: ${first_alarm:-none}${first_alarm:+ ($(signal "$first_alarm"))}"
  echo "- Recovered (self-heal alarm back to OK): ${recovered:-not recovered in this window}"
  echo
  echo "## Correlated timeline"
  echo
  echo "| Time (UTC) | Source | Event | Signal |"
  echo "|---|---|---|---|"
  while IFS=$'\t' read -r ts name summary; do
    [[ -z "$ts" ]] && continue
    echo "| ${ts} | ${name} | ${summary} | $(signal "$name") |"
  done <<< "$timeline"
  echo
  echo "## DevOps Guru insights"
  echo
  if [[ -n "$guru_insights" ]]; then
    echo "| Id | Severity | Name |"
    echo "|---|---|---|"
    while IFS=$'\t' read -r id sev name; do
      [[ -n "$id" ]] && echo "| ${id} | ${sev} | ${name} |"
    done <<< "$guru_insights"
  else
    echo "None in this window (DevOps Guru disabled, unavailable, or still building its baseline)."
    echo "The correlation above comes from CloudWatch anomaly detection."
  fi
} > "$out/insight-summary.md"

echo "Evidence written to $out (start with insight-summary.md)"
