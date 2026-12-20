output "account_id" {
  value = data.aws_caller_identity.current.account_id
}

output "region" {
  value = data.aws_region.current.region
}

output "ami_used" {
  value = data.aws_ami.ubuntu.name
}

output "vpc_from_remote_state" {
  value = local.vpc_id
}

output "vpc_from_data_source" {
  value = data.aws_vpc.shared.id
}

output "app_url" {
  value = "http://${aws_instance.app.public_ip}"
}

output "backup_bucket_arn" {
  value = aws_s3_bucket.backup.arn
}
