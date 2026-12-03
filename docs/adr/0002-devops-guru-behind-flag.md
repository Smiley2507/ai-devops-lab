# 2. DevOps Guru behind a flag, CloudWatch anomaly detection always on

## Status
Accepted

## Context
The lab asks for Amazon DevOps Guru, or a similar service, to correlate anomalies. AWS stopped onboarding new DevOps Guru customers on 2026-10-29, and support ends on 2027-09-30 ([end of support](https://docs.aws.amazon.com/devops-guru/latest/userguide/devops-guru-end-of-support.html)). A fresh sandbox account may therefore be unable to enable it.

## Decision
- DevOps Guru sits behind `enable_devops_guru`, which defaults to `true`. Its resource collection uses the `DevOps-Guru-App` tag, and every resource in the stack carries that tag.
- CloudWatch anomaly detection is always deployed. It is ML-based, needs no opt-in, and AWS names it as a replacement. It models expected bands for latency and error rate and alarms when a value leaves its band.

## Consequences
- The lab still produces ML-backed anomaly evidence when DevOps Guru is unavailable. In that case, set `enable_devops_guru = false`.
- Both evidence sources are exported by `scripts/export-insights.sh`.
