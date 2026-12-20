# The infrastructure the PIPELINE manages. Kept tiny and free: one S3 bucket.
terraform {
  required_version = ">= 1.10.0"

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

variable "your_name" {
  type    = string
  default = "yourname" # CHANGE
}

variable "environment" {
  type    = string
  default = "dev"
}

resource "aws_s3_bucket" "demo" {
  bucket        = "cicd-demo-${var.your_name}-${var.environment}"
  force_destroy = true

  tags = {
    Environment = var.environment
    DeployedBy  = "github-actions"
  }
}

resource "aws_s3_bucket_public_access_block" "demo" {
  bucket                  = aws_s3_bucket.demo.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

output "bucket_name" {
  value = aws_s3_bucket.demo.bucket
}
