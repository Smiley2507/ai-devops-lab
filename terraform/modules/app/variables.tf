variable "name" {
  description = "Name prefix for the app resources."
  type        = string
}

variable "vpc_id" {
  description = "VPC to deploy into."
  type        = string
}

variable "vpc_cidr" {
  description = "VPC CIDR, used to scope ALB egress."
  type        = string
}

variable "public_subnets" {
  description = "Subnets for the ALB."
  type        = list(string)
}

variable "private_subnets" {
  description = "Subnets for the web servers."
  type        = list(string)
}

variable "allowed_ingress_cidrs" {
  description = "CIDR blocks allowed to reach the ALB."
  type        = list(string)
}

variable "instance_type" {
  description = "EC2 instance type."
  type        = string
}

variable "min_size" {
  description = "Minimum ASG size."
  type        = number
}

variable "max_size" {
  description = "Maximum ASG size."
  type        = number
}

variable "app_port" {
  description = "Port the web server listens on."
  type        = number
  default     = 8080
}

variable "app_source" {
  description = "Source code of the web server (app.py)."
  type        = string
}

variable "tags" {
  description = "Tags applied to the ASG and propagated to instances."
  type        = map(string)
  default     = {}
}
