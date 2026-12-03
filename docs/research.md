# Research notes (checked 2026-12-03)

These are the primary-source facts the implementation relies on.

## DevOps Guru availability
- AWS stopped taking new DevOps Guru customers on 2026-10-29. Support ends on 2027-09-30.
- AWS recommends CloudWatch anomaly detection or Amazon DevOps Agent as replacements.
- Sources: https://docs.aws.amazon.com/devops-guru/latest/userguide/devops-guru-end-of-support.html and https://docs.aws.amazon.com/devops-guru/latest/userguide/devops-guru-transition.html

## Terraform and the AWS provider
- Terraform: latest is 1.17.3.
- hashicorp/aws: latest is 6.74.0, pinned as `~> 6.0`.
- Two v6 changes that affect this lab:
  - Resources accept a per-resource `region` argument.
  - The `aws_region.name` attribute is deprecated; use `region` instead.
  - Source: https://github.com/hashicorp/terraform-provider-aws/blob/main/website/docs/guides/version-6-upgrade.html.markdown
- S3 backend: native locking with `use_lockfile = true` has been generally available since 1.11, and `dynamodb_table` is deprecated. Source: https://github.com/hashicorp/terraform/blob/v1.11/CHANGELOG.md

## terraform-aws-modules
| Module | Version | Notes |
|---|---|---|
| vpc | 6.9.0 | requires provider v6 |
| alb | 10.5.1 | `listeners` and `target_groups` are maps; listener `forward.target_group_key`; `create_attachment = false` for ASG targets |
| autoscaling | 9.3.2 | `traffic_source_attachments` replaces `target_group_arns`; IMDSv2 is the default |
| lambda | 8.13.3 | requires Terraform >= 1.10 |

Source: https://registry.terraform.io/namespaces/terraform-aws-modules

## Golden signal metrics
Source: https://docs.aws.amazon.com/elasticloadbalancing/latest/application/load-balancer-cloudwatch-metrics.html
- **Namespace and dimension:** ALB metrics are in `AWS/ApplicationELB`. The dimension is `LoadBalancer = aws_lb.arn_suffix`.
- **Latency:** `TargetResponseTime`.
- **Traffic:** `RequestCount` (Sum).
- **Errors:** `HTTPCode_Target_5XX_Count` and `HTTPCode_ELB_5XX_Count` (Sum).
- **Saturation:** `AWS/EC2` `CPUUtilization` with the `AutoScalingGroupName` dimension.

**Alarm settings**
- The 5xx metrics only report when there are errors, so set `treat_missing_data = "notBreaching"`. Source: https://docs.aws.amazon.com/AmazonCloudWatch/latest/monitoring/alarms-and-missing-data.html
- The error-rate alarm uses metric math. Source: https://docs.aws.amazon.com/AmazonCloudWatch/latest/monitoring/Create-alarm-on-metric-math-expression.html

## EventBridge
- Alarm state change event: `source = aws.cloudwatch`, `detail-type = CloudWatch Alarm State Change`, plus `detail.alarmName` and `detail.state.value`. Source: https://docs.aws.amazon.com/AmazonCloudWatch/latest/monitoring/cloudwatch-and-eventbridge.html
- A Lambda target needs `aws_lambda_permission` with `principal = events.amazonaws.com` and the rule's `source_arn`. Source: https://docs.aws.amazon.com/eventbridge/latest/userguide/eb-use-resource-based.html

## DevOps Guru resources
- `aws_devopsguru_resource_collection` with `type = AWS_TAGS`.
  - The tag key must start with `DevOps-Guru-`, and resources must use exactly the same casing.
  - Only one collection type can be active per account.
  - Source: https://github.com/hashicorp/terraform-provider-aws/blob/main/website/docs/r/devopsguru_resource_collection.html.markdown
- DevOps Guru analyzes EC2 at the ASG level, plus ELB and Lambda. Source: https://docs.aws.amazon.com/devops-guru/latest/userguide/coverage.html
- To export insights:
  - Run `list-insights`, where `--status-filter` is required.
  - Then run `describe-insight`, `list-anomalies-for-insight` and `list-recommendations`.
  - Source: https://docs.aws.amazon.com/cli/latest/reference/devops-guru/list-insights.html

## GitHub Actions
Action versions:
- `aws-actions/configure-aws-credentials@v6`
- `hashicorp/setup-terraform@v4`
- `terraform-linters/setup-tflint@v6`
- `bridgecrewio/checkov-action@v12`
- `actions/checkout@v6`

OIDC:
- The workflow needs `permissions: id-token: write`.
- The trust policy checks `aud = sts.amazonaws.com` and a `sub` value of the form `repo:ORG/REPO:...`.
- Repos created after 2026-07-15 use an immutable-ID `sub` format.
- Source: https://docs.github.com/en/actions/how-tos/secure-your-work/security-harden-deployments/oidc-in-aws

## Amazon Linux 2023
- AMI SSM parameter: `/aws/service/ami-amazon-linux-latest/al2023-ami-kernel-default-x86_64`. Source: https://docs.aws.amazon.com/linux/al2023/ug/ec2.html
- The SSM Agent comes preinstalled. Source: https://docs.aws.amazon.com/systems-manager/latest/userguide/ami-preinstalled-agent.html
