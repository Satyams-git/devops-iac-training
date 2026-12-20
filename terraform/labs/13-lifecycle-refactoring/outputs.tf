output "buckets" {
  value = {
    important = aws_s3_bucket.important.bucket
    data      = aws_s3_bucket.data.bucket
    logs      = aws_s3_bucket.logs.bucket
  }
}

output "security_group_id" {
  value = aws_security_group.web.id
}

output "deployment_id" {
  value = random_id.deployment_id.hex
}
