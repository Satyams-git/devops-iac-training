output "classic_secret_arn" {
  value = aws_secretsmanager_secret.db_classic.arn
}

output "modern_secret_arn" {
  value = aws_secretsmanager_secret.db_modern.arn
}

# An output that contains a sensitive value MUST be marked sensitive,
# otherwise terraform plan fails with "Output refers to sensitive values".
output "api_key_from_ssm" {
  value     = data.aws_ssm_parameter.api_key.value
  sensitive = true
}
