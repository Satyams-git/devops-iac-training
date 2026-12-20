resource "aws_s3_bucket" "my_bucket" {
  # Bucket name must be globally unique.
  # Bucket names are globally unique. If you get "BucketAlreadyExists", change the name slightly (e.g. add -01)
  bucket = "terraform-learning-yourname-2026" # CHANGE "yourname": S3 bucket names are globally unique

  tags = {
    Name        = "Terraform S3 Bucket"
    Environment = "Dev"
  }
}
