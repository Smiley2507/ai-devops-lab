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
