output "state_bucket" {
  description = "S3 bucket holding the main stack's state; use it in terraform/backend.hcl."
  value       = aws_s3_bucket.state.bucket
}

output "plan_role_arn" {
  description = "Set as the AWS_PLAN_ROLE_ARN repository variable."
  value       = aws_iam_role.github["plan"].arn
}

output "apply_role_arn" {
  description = "Set as the AWS_APPLY_ROLE_ARN variable of the production environment."
  value       = aws_iam_role.github["apply"].arn
}
