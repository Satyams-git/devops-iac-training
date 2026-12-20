# S3 bucket to store the state file
resource "aws_s3_bucket" "remote_s3" {
  # Bucket names are globally unique. If you get "BucketAlreadyExists", change the name slightly (e.g. add -01)
  bucket = "tf-state-yourname-2026" # CHANGE "yourname": S3 bucket names are globally unique

  # To keep lab cleanup easy: on destroy, all objects inside the bucket are deleted
  # (including all old versions). Remove this in production.
  force_destroy = true

  tags = {
    Name = "tf-state-yourname-2026"
  }
}

# Versioning: keeps the old version of every state change
resource "aws_s3_bucket_versioning" "remote_s3_versioning" {
  bucket = aws_s3_bucket.remote_s3.id

  versioning_configuration {
    status = "Enabled"
  }
}

# Encryption (AES256 / SSE-S3)
resource "aws_s3_bucket_server_side_encryption_configuration" "tf_state_encryption" {
  bucket = aws_s3_bucket.remote_s3.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

# Make sure the bucket can never become public
resource "aws_s3_bucket_public_access_block" "remote_s3_block" {
  bucket = aws_s3_bucket.remote_s3.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}
