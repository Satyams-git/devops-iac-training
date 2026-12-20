output "role_arn" {
  description = "Save this as the GitHub secret AWS_ROLE_ARN"
  value       = aws_iam_role.github_actions.arn
}

output "state_bucket" {
  description = "Put this name into infra/backend.tf"
  value       = aws_s3_bucket.state.bucket
}
