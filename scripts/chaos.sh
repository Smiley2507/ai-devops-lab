#!/usr/bin/env bash
# Usage: CHAOS_TOKEN=... ./scripts/chaos.sh <errors|cpu|reset> <base-url> [duration-seconds]
set -euo pipefail

mode="${1:?mode required: errors|cpu|reset}"
base_url="${2:?base url required, e.g. http://my-alb.us-east-1.elb.amazonaws.com}"
duration="${3:-600}"
: "${CHAOS_TOKEN:?export CHAOS_TOKEN first (see README)}"

case "$mode" in
  errors) path="errors?rate=${ERROR_RATE:-0.5}" ;;
  cpu)    path="cpu?seconds=${duration}" ;;
  reset)  path="reset" ;;
  *)      echo "unknown mode: $mode" >&2; exit 1 ;;
esac

# The ALB spreads requests across instances, so send the toggle several times to reach all of them.
for _ in $(seq 1 "${TOGGLE_REPEATS:-10}"); do
  curl -fsS -X POST -H "X-Chaos-Token: ${CHAOS_TOKEN}" "${base_url}/chaos/${path}"
  echo
done

[[ "$mode" == "reset" ]] && exit 0

echo "Sending traffic to ${base_url}/ for ${duration}s ..."
end=$((SECONDS + duration))
while (( SECONDS < end )); do
  for _ in $(seq 1 20); do
    curl -s -o /dev/null -w "%{http_code}\n" "${base_url}/" &
  done
  wait
  sleep 1
done | sort | uniq -c
