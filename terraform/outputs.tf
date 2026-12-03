output "app_url" {
  description = "Public URL of the web app."
  value       = "http://${module.app.alb_dns_name}"
}

output "chaos_token_parameter" {
  description = "SSM parameter holding the chaos token."
  value       = module.app.chaos_token_parameter
}

output "asg_name" {
  description = "Name of the web server Auto Scaling group."
  value       = module.app.asg_name
}

output "dashboard_url" {
  description = "Golden Signals dashboard in the CloudWatch console."
  value       = "https://${var.region}.console.aws.amazon.com/cloudwatch/home?region=${var.region}#dashboards/dashboard/${module.monitoring.dashboard_name}"
}

output "self_heal_log_group" {
  description = "CloudWatch log group of the self-heal Lambda."
  value       = module.remediation.log_group_name
}
