data "aws_caller_identity" "current" {}
data "aws_region" "current" {}

locals {
  function_name = "${var.name}-self-heal"
  account_id    = data.aws_caller_identity.current.account_id
  region        = data.aws_region.current.region
}

data "archive_file" "handler" {
  type        = "zip"
  source_file = var.source_file
  output_path = "${path.root}/.build/${local.function_name}.zip"
}

resource "aws_cloudwatch_log_group" "self_heal" {
  name              = "/aws/lambda/${local.function_name}"
  retention_in_days = 14
}

data "aws_iam_policy_document" "assume_lambda" {
  statement {
    actions = ["sts:AssumeRole"]

    principals {
      type        = "Service"
      identifiers = ["lambda.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "self_heal" {
  name               = local.function_name
  assume_role_policy = data.aws_iam_policy_document.assume_lambda.json
}

data "aws_iam_policy_document" "self_heal" {
  statement {
    sid       = "Logs"
    actions   = ["logs:CreateLogStream", "logs:PutLogEvents"]
    resources = ["${aws_cloudwatch_log_group.self_heal.arn}:*"]
  }

  statement {
    sid       = "DescribeAsg"
    actions   = ["autoscaling:DescribeAutoScalingGroups"]
    resources = ["*"] # Describe actions do not support resource-level permissions.
  }

  statement {
    sid       = "ScaleOut"
    actions   = ["autoscaling:SetDesiredCapacity"]
    resources = [var.asg_arn]
  }

  statement {
    sid       = "RunRestartDocument"
    actions   = ["ssm:SendCommand"]
    resources = ["arn:aws:ssm:${local.region}::document/AWS-RunShellScript"]
  }

  statement {
    sid       = "RestartOnAsgInstancesOnly"
    actions   = ["ssm:SendCommand"]
    resources = ["arn:aws:ec2:${local.region}:${local.account_id}:instance/*"]

    condition {
      test     = "StringEquals"
      variable = "ssm:resourceTag/aws:autoscaling:groupName"
      values   = [var.asg_name]
    }
  }

  statement {
    sid       = "AuditMessage"
    actions   = ["sns:Publish"]
    resources = [var.alerts_topic_arn]
  }

  statement {
    sid       = "EncryptedTopic"
    actions   = ["kms:GenerateDataKey", "kms:Decrypt"]
    resources = [var.alerts_kms_key_arn]
  }
}

resource "aws_iam_role_policy" "self_heal" {
  name   = local.function_name
  role   = aws_iam_role.self_heal.id
  policy = data.aws_iam_policy_document.self_heal.json
}

resource "aws_iam_role_policy_attachment" "xray" {
  role       = aws_iam_role.self_heal.name
  policy_arn = "arn:aws:iam::aws:policy/AWSXRayDaemonWriteAccess"
}

resource "aws_lambda_function" "self_heal" {
  function_name    = local.function_name
  description      = "Restarts the app and scales the ASG out when ${var.alarm_name} fires."
  role             = aws_iam_role.self_heal.arn
  runtime          = "python3.13"
  architectures    = ["arm64"]
  handler          = "handler.handler"
  filename         = data.archive_file.handler.output_path
  source_code_hash = data.archive_file.handler.output_base64sha256
  timeout          = 30
  memory_size      = 128

  # One self-heal at a time: concurrent runs would scale out twice for the same incident.
  reserved_concurrent_executions = 1

  environment {
    variables = {
      ASG_NAME      = var.asg_name
      SNS_TOPIC_ARN = var.alerts_topic_arn
    }
  }

  logging_config {
    log_format = "Text"
    log_group  = aws_cloudwatch_log_group.self_heal.name
  }

  tracing_config {
    mode = "Active"
  }

  depends_on = [aws_iam_role_policy.self_heal]
}

resource "aws_cloudwatch_event_rule" "alarm" {
  name        = "${var.name}-self-heal-on-alarm"
  description = "Self-heal when ${var.alarm_name} enters ALARM."

  event_pattern = jsonencode({
    source      = ["aws.cloudwatch"]
    detail-type = ["CloudWatch Alarm State Change"]
    detail = {
      alarmName = [var.alarm_name]
      state     = { value = ["ALARM"] }
    }
  })
}

resource "aws_cloudwatch_event_target" "self_heal" {
  rule = aws_cloudwatch_event_rule.alarm.name
  arn  = aws_lambda_function.self_heal.arn

  retry_policy {
    maximum_retry_attempts       = 2
    maximum_event_age_in_seconds = 300
  }
}

resource "aws_lambda_permission" "eventbridge" {
  statement_id  = "AllowEventBridgeInvoke"
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.self_heal.function_name
  principal     = "events.amazonaws.com"
  source_arn    = aws_cloudwatch_event_rule.alarm.arn
}
