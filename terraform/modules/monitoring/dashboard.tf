data "aws_region" "current" {}

locals {
  region = data.aws_region.current.region
  lb     = ["LoadBalancer", var.alb_arn_suffix]

  widgets = [
    {
      title = "Latency: target response time (s)"
      metrics = [
        ["AWS/ApplicationELB", "TargetResponseTime", local.lb[0], local.lb[1], { stat = "p50", id = "p50" }],
        ["...", { stat = "p90", id = "m1" }],
        ["...", { stat = "p99", id = "p99" }],
        [{ expression = "ANOMALY_DETECTION_BAND(m1, 2)", label = "p90 expected band", id = "band" }],
      ]
    },
    {
      title = "Traffic: requests per minute"
      metrics = [
        ["AWS/ApplicationELB", "RequestCount", local.lb[0], local.lb[1], { stat = "Sum" }],
      ]
    },
    {
      title = "Errors: Error Rate (%) and 5xx counts"
      metrics = [
        ["AWS/ApplicationELB", "RequestCount", local.lb[0], local.lb[1], { stat = "Sum", id = "m1", visible = false }],
        [".", "HTTPCode_Target_5XX_Count", ".", ".", { stat = "Sum", id = "m2" }],
        [".", "HTTPCode_ELB_5XX_Count", ".", ".", { stat = "Sum", id = "m3" }],
        [{ expression = local.error_rate_expression, label = "Error Rate (%)", id = "rate", yAxis = "right" }],
      ]
      annotations = { horizontal = [{ value = var.error_rate_threshold, label = "Incident threshold", yAxis = "right" }] }
    },
    {
      title = "Saturation: CPU and fleet size"
      metrics = [
        ["AWS/EC2", "CPUUtilization", "AutoScalingGroupName", var.asg_name, { stat = "Average" }],
        ["AWS/AutoScaling", "GroupInServiceInstances", "AutoScalingGroupName", var.asg_name, { stat = "Average", yAxis = "right" }],
        ["AWS/ApplicationELB", "UnHealthyHostCount", "TargetGroup", var.target_group_arn_suffix, local.lb[0], local.lb[1], { stat = "Maximum", yAxis = "right" }],
      ]
    },
  ]
}

resource "aws_cloudwatch_dashboard" "golden_signals" {
  dashboard_name = "${var.name}-golden-signals"

  dashboard_body = jsonencode({
    widgets = concat(
      [for i, w in local.widgets : {
        type   = "metric"
        x      = (i % 2) * 12
        y      = floor(i / 2) * 6
        width  = 12
        height = 6
        properties = merge({
          title   = w.title
          region  = local.region
          view    = "timeSeries"
          period  = 60
          metrics = w.metrics
        }, try({ annotations = w.annotations }, {}))
      }],
      [{
        type   = "alarm"
        x      = 0
        y      = 12
        width  = 24
        height = 3
        properties = {
          title = "Alarms"
          alarms = concat(
            [aws_cloudwatch_metric_alarm.error_rate_self_heal.arn, aws_cloudwatch_metric_alarm.error_rate_escalation.arn],
            [for a in aws_cloudwatch_metric_alarm.anomaly : a.arn],
          )
        }
      }],
    )
  })
}
