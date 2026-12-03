output "function_name" {
  description = "Name of the self-heal Lambda."
  value       = aws_lambda_function.self_heal.function_name
}

output "log_group_name" {
  description = "Log group of the self-heal Lambda."
  value       = aws_cloudwatch_log_group.self_heal.name
}
