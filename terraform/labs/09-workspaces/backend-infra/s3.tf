resource "aws_s3_bucket" "remote_s3" {
  # Use the SAME bucket name in the main.tf backend block.
  bucket        = "tf-state-ws-yourname-2026" # CHANGE "yourname": S3 bucket names are globally unique
  force_destroy = true # for easy lab cleanup

  tags = {
    Name = "tf-state-ws-yourname-2026"
  }
}

resource "aws_s3_bucket_versioning" "remote_s3_versioning" {
  bucket = aws_s3_bucket.remote_s3.id

  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_public_access_block" "remote_s3_block" {
  bucket = aws_s3_bucket.remote_s3.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}
