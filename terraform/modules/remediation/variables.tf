variable "name" {
  description = "Name prefix for remediation resources."
  type        = string
}

variable "alarm_name" {
  description = "Alarm whose transition to ALARM triggers self-healing."
  type        = string
}

variable "asg_name" {
  description = "Auto Scaling group to heal."
  type        = string
}

variable "asg_arn" {
  description = "ARN of the Auto Scaling group to heal."
  type        = string
}

variable "alerts_topic_arn" {
  description = "SNS topic receiving the audit message after each self-heal."
  type        = string
}

variable "alerts_kms_key_arn" {
  description = "KMS key encrypting the alerts topic."
  type        = string
}

variable "source_file" {
  description = "Path to the Lambda handler source."
  type        = string
}
