output "alb_dns_name" {
  description = "DNS name of the ALB."
  value       = module.alb.dns_name
}

output "alb_arn_suffix" {
  description = "ARN suffix of the ALB, used as the LoadBalancer metric dimension."
  value       = module.alb.arn_suffix
}

output "alb_arn" {
  description = "ARN of the ALB."
  value       = module.alb.arn
}

output "target_group_arn_suffix" {
  description = "ARN suffix of the target group, used as the TargetGroup metric dimension."
  value       = module.alb.target_groups["app"].arn_suffix
}

output "asg_name" {
  description = "Name of the Auto Scaling group."
  value       = module.asg.autoscaling_group_name
}

output "asg_arn" {
  description = "ARN of the Auto Scaling group."
  value       = module.asg.autoscaling_group_arn
}

output "chaos_token_parameter" {
  description = "Name of the SSM parameter holding the chaos token."
  value       = aws_ssm_parameter.chaos_token.name
}
