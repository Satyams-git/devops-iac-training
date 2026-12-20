terraform {
  required_version = ">= 1.10.0"

  # ---------------------------------------------------------------
  # Uncomment this backend block in STEP 3.
  # After uncommenting, run:  terraform init -migrate-state
  # ---------------------------------------------------------------
  # backend "s3" {
  #   bucket       = "tf-state-yourname-2026"
  #   key          = "global/statefile/terraform.tfstate"
  #   region       = "ap-south-1"
  #   use_lockfile = true   # S3 native locking (no DynamoDB table needed)
  #   encrypt      = true
  # }

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }
}

provider "aws" {
  region = var.aws_region
}
