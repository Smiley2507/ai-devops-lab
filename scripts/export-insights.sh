#!/usr/bin/env bash
# Export AI/ML evidence for the last incident into docs/insights/<timestamp>/:
#   - DevOps Guru reactive insights with their anomalies and recommendations (if enabled)
#   - CloudWatch alarm history for the self-heal, escalation and anomaly-detection alarms
# Usage: ./scripts/export-insights.sh [project-name] [hours-back]
set -euo pipefail

project="${1:-techstream}"
hours="${2:-24}"
region="${AWS_REGION:-us-east-1}"
out="docs/insights/$(date -u +%Y%m%dT%H%M%SZ)"
start="$(date -u -d "-${hours} hours" +%Y-%m-%dT%H:%M:%SZ)"
end="$(date -u +%Y-%m-%dT%H:%M:%SZ)"
mkdir -p "$out"

aws_() { aws --region "$region" --output json "$@"; }

echo "Exporting DevOps Guru insights since ${start} ..."
filter="{\"Any\":{\"Type\":\"REACTIVE\",\"StartTimeRange\":{\"FromTime\":\"${start}\",\"ToTime\":\"${end}\"}}}"
if aws_ devops-guru list-insights --status-filter "$filter" > "$out/insights.json" 2> "$out/devops-guru-error.txt"; then
  rm -f "$out/devops-guru-error.txt"
  for id in $(aws_ devops-guru list-insights --status-filter "$filter" \
      --query 'ReactiveInsights[].Id' --output text); do
    aws_ devops-guru describe-insight --id "$id" > "$out/insight-${id}.json"
    aws_ devops-guru list-anomalies-for-insight --insight-id "$id" > "$out/anomalies-${id}.json"
    aws_ devops-guru list-recommendations --insight-id "$id" > "$out/recommendations-${id}.json"
  done
else
  echo "DevOps Guru unavailable (see $out/devops-guru-error.txt); exporting CloudWatch evidence only."
fi

echo "Exporting CloudWatch alarm history ..."
for alarm in "${project}-error-rate-self-heal" "${project}-error-rate-escalation" \
             "${project}-latency-anomaly" "${project}-target-5xx-anomaly"; do
  aws_ cloudwatch describe-alarm-history --alarm-name "$alarm" \
    --history-item-type StateUpdate --start-date "$start" --end-date "$end" \
    > "$out/alarm-history-${alarm}.json"
done

echo "Exporting self-heal Lambda log events ..."
aws_ logs filter-log-events --log-group-name "/aws/lambda/${project}-self-heal" \
  --start-time "$(date -u -d "$start" +%s)000" --filter-pattern '"self-heal actions"' \
  > "$out/self-heal-actions.json"

echo "Evidence written to $out"
