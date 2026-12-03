variable "tag_key" {
  description = "Tag key that scopes DevOps Guru analysis; must start with DevOps-Guru- and match resource tags exactly."
  type        = string

  validation {
    condition     = startswith(lower(var.tag_key), "devops-guru-")
    error_message = "DevOps Guru tag keys must start with DevOps-Guru-."
  }
}

variable "tag_value" {
  description = "Tag value identifying this application."
  type        = string
}

variable "alerts_topic_arn" {
  description = "SNS topic receiving DevOps Guru insights."
  type        = string
}
