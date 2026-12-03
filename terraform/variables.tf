variable "region" {
  description = "AWS region to deploy into."
  type        = string
  default     = "us-east-1"
}

variable "project" {
  description = "Project name, used as a prefix for every resource."
  type        = string
  default     = "techstream"
}

variable "environment" {
  description = "Environment name, added as a tag."
  type        = string
  default     = "lab"
}

variable "vpc_cidr" {
  description = "CIDR block of the VPC."
  type        = string
  default     = "10.0.0.0/16"
}

variable "instance_type" {
  description = "EC2 instance type for the web servers."
  type        = string
  default     = "t3.micro"
}

variable "asg_min_size" {
  description = "Minimum number of web servers."
  type        = number
  default     = 2
}

variable "asg_max_size" {
  description = "Maximum number of web servers; the remediation never scales past it."
  type        = number
  default     = 4
}

variable "allowed_ingress_cidrs" {
  description = "CIDR blocks allowed to reach the ALB on port 80."
  type        = list(string)
  default     = ["0.0.0.0/0"]
}

variable "alert_email" {
  description = "On-call email subscribed to escalation alerts. Leave empty to skip the subscription."
  type        = string
  default     = ""
}

variable "error_rate_threshold" {
  description = "Error Rate (%) that defines an incident."
  type        = number
  default     = 5
}

variable "escalation_minutes" {
  description = "Minutes an incident may last before the on-call engineer is paged."
  type        = number
  default     = 10
}

variable "enable_devops_guru" {
  description = "Enable Amazon DevOps Guru. It is closed to new customers since 2026-10-29, so set false if the account cannot enable it."
  type        = bool
  default     = true
}
