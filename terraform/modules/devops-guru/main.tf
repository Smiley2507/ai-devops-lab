# Only one resource collection type can be active per account.
resource "aws_devopsguru_resource_collection" "app" {
  type = "AWS_TAGS"

  tags {
    app_boundary_key = var.tag_key
    tag_values       = [var.tag_value]
  }
}

resource "aws_devopsguru_notification_channel" "alerts" {
  sns {
    topic_arn = var.alerts_topic_arn
  }

  filters {
    message_types = ["NEW_INSIGHT", "CLOSED_INSIGHT", "SEVERITY_UPGRADED"]
  }
}
