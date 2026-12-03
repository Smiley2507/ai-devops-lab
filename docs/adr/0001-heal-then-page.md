# 1. Heal first, page only if healing fails

## Status
Accepted

## Context
TechStream wants to cut MTTR and stop waking engineers for incidents a restart would fix. A single alarm that both remediates and pages would wake someone for every blip.

## Decision
Two alarms share the same Error Rate expression:
- **Fast alarm**: Error Rate > 5% for 2 consecutive minutes. It routes through EventBridge to the remediation Lambda.
- **Escalation alarm**: Error Rate > 5% for 10 consecutive minutes. It notifies the on-call engineer over SNS.

The Lambda posts an audit message to the same SNS topic every time it acts.

## Consequences
- Engineers are paged only when self-healing did not bring the Error Rate back down.
- A real outage pages up to about 8 minutes later than a single alarm would.
- Both thresholds live in Terraform variables, so they can be tuned.
