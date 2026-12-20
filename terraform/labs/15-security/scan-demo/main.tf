# ⚠️ DO NOT APPLY. This file is deliberately insecure.
# It exists only so that tflint / checkov / trivy have something to report.

terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }
}

provider "aws" {
  region = "ap-south-1"
}

# Hard-coded secret in code
variable "db_password" {
  default = "Admin@123"
}

# Bucket with no encryption config, no versioning, no public access block
resource "aws_s3_bucket" "public_data" {
  bucket = "scan-demo-public-data"
}

# SSH open to the whole internet
resource "aws_security_group" "open" {
  name = "scan-demo-open"

  ingress {
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

# Previous-generation instance type, unencrypted root disk, IMDSv1 allowed
resource "aws_instance" "old" {
  ami           = "ami-0123456789abcdef0"
  instance_type = "t1.micro"

  metadata_options {
    http_tokens = "optional"
  }

  root_block_device {
    encrypted = false
  }
}
