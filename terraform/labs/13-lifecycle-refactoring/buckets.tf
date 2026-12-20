# ---------- prevent_destroy ----------
# Terraform refuses any plan that would delete this bucket.
# To delete it in cleanup: change to false, then terraform destroy.
resource "aws_s3_bucket" "important" {
  bucket        = "lc-important-${random_pet.suffix.id}"
  force_destroy = true

  lifecycle {
    prevent_destroy = true
  }
}

# ---------- ignore_changes ----------
# Someone (or another tool) edits tags in the Console. Terraform ignores those edits.
resource "aws_s3_bucket" "data" {
  bucket        = "lc-data-${random_pet.suffix.id}"
  force_destroy = true

  tags = {
    Owner = "platform-team"
  }

  lifecycle {
    ignore_changes = [tags]
  }
}

# ---------- depends_on ----------
# Terraform cannot see that the object should only be uploaded AFTER versioning is on,
# because the object does not reference the versioning resource. depends_on adds the order.
resource "aws_s3_bucket_versioning" "data" {
  bucket = aws_s3_bucket.data.id
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_object" "readme" {
  bucket  = aws_s3_bucket.data.id
  key     = "README.txt"
  content = "Uploaded after versioning was enabled."

  depends_on = [aws_s3_bucket_versioning.data]
}

# ---------- precondition / postcondition ----------
variable "bucket_purpose" {
  type    = string
  default = "logs"
}

resource "aws_s3_bucket" "logs" {
  bucket        = "lc-${var.bucket_purpose}-${random_pet.suffix.id}"
  force_destroy = true

  lifecycle {
    precondition {
      condition     = length("lc-${var.bucket_purpose}-${random_pet.suffix.id}") <= 63
      error_message = "S3 bucket names can be at most 63 characters."
    }
    postcondition {
      condition     = self.region == "ap-south-1"
      error_message = "The bucket was not created in ap-south-1."
    }
  }
}
