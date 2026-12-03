variable "name" {
  description = "Name prefix for monitoring resources."
  type        = string
}

variable "alb_arn_suffix" {
  description = "ALB ARN suffix (LoadBalancer dimension)."
  type        = string
}

variable "target_group_arn_suffix" {
  description = "Target group ARN suffix (TargetGroup dimension)."
  type        = string
}

variable "asg_name" {
  description = "Auto Scaling group name (AutoScalingGroupName dimension)."
  type        = string
}

variable "error_rate_threshold" {
  description = "Error Rate (%) above which an incident starts."
  type        = number
}

variable "escalation_minutes" {
  description = "Minutes above the threshold before the on-call engineer is paged."
  type        = number

  validation {
    condition     = var.escalation_minutes > 2
    error_message = "Escalation must wait longer than the 2-minute self-heal alarm."
  }
}

variable "alert_email" {
  description = "Email subscribed to the alerts topic; empty to skip."
  type        = string
  default     = ""
}
