locals {
  alb_dimensions = { LoadBalancer = var.alb_arn_suffix }

  # Error Rate = (target 5xx + ALB 5xx) / requests * 100. FILL covers minutes without errors.
  error_rate_queries = {
    requests   = { id = "m1", metric = "RequestCount" }
    target_5xx = { id = "m2", metric = "HTTPCode_Target_5XX_Count" }
    elb_5xx    = { id = "m3", metric = "HTTPCode_ELB_5XX_Count" }
  }
  error_rate_expression = "100 * (FILL(m2, 0) + FILL(m3, 0)) / m1"
}

resource "aws_cloudwatch_metric_alarm" "error_rate_self_heal" {
  alarm_name          = "${var.name}-error-rate-self-heal"
  alarm_description   = "Error Rate above ${var.error_rate_threshold}% for 2 minutes. EventBridge triggers the self-heal Lambda."
  comparison_operator = "GreaterThanThreshold"
  threshold           = var.error_rate_threshold
  evaluation_periods  = 2
  datapoints_to_alarm = 2
  treat_missing_data  = "notBreaching"

  metric_query {
    id          = "error_rate"
    expression  = local.error_rate_expression
    label       = "Error Rate (%)"
    return_data = true
  }

  dynamic "metric_query" {
    for_each = local.error_rate_queries

    content {
      id = metric_query.value.id

      metric {
        namespace   = "AWS/ApplicationELB"
        metric_name = metric_query.value.metric
        dimensions  = local.alb_dimensions
        period      = 60
        stat        = "Sum"
      }
    }
  }
}

resource "aws_cloudwatch_metric_alarm" "error_rate_escalation" {
  alarm_name          = "${var.name}-error-rate-escalation"
  alarm_description   = "Error Rate above ${var.error_rate_threshold}% for ${var.escalation_minutes} minutes: self-heal did not work, paging on-call."
  comparison_operator = "GreaterThanThreshold"
  threshold           = var.error_rate_threshold
  evaluation_periods  = var.escalation_minutes
  datapoints_to_alarm = var.escalation_minutes
  treat_missing_data  = "notBreaching"
  alarm_actions       = [aws_sns_topic.alerts.arn]
  ok_actions          = [aws_sns_topic.alerts.arn]

  metric_query {
    id          = "error_rate"
    expression  = local.error_rate_expression
    label       = "Error Rate (%)"
    return_data = true
  }

  dynamic "metric_query" {
    for_each = local.error_rate_queries

    content {
      id = metric_query.value.id

      metric {
        namespace   = "AWS/ApplicationELB"
        metric_name = metric_query.value.metric
        dimensions  = local.alb_dimensions
        period      = 60
        stat        = "Sum"
      }
    }
  }
}

# ML anomaly detection: CloudWatch learns each metric's normal band and alarms when it leaves it.
locals {
  anomaly_metrics = {
    latency    = { metric = "TargetResponseTime", stat = "p90" }
    target-5xx = { metric = "HTTPCode_Target_5XX_Count", stat = "Sum" }
  }
}

resource "aws_cloudwatch_metric_alarm" "anomaly" {
  for_each = local.anomaly_metrics

  alarm_name          = "${var.name}-${each.key}-anomaly"
  alarm_description   = "${each.value.metric} is outside the band CloudWatch anomaly detection expects."
  comparison_operator = "GreaterThanUpperThreshold"
  evaluation_periods  = 3
  datapoints_to_alarm = 2
  threshold_metric_id = "band"
  treat_missing_data  = "notBreaching"

  metric_query {
    id          = "band"
    expression  = "ANOMALY_DETECTION_BAND(m1, 2)"
    label       = "${each.value.metric} expected band"
    return_data = true
  }

  metric_query {
    id          = "m1"
    return_data = true

    metric {
      namespace   = "AWS/ApplicationELB"
      metric_name = each.value.metric
      dimensions  = local.alb_dimensions
      period      = 60
      stat        = each.value.stat
    }
  }
}
