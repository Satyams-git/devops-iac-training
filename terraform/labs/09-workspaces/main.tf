terraform {
  required_version = ">= 1.10.0"

  backend "s3" {
    bucket       = "tf-state-ws-yourname-2026" # SAME name as in backend-infra/s3.tf
    key          = "global/terraform.tfstate"
    region       = "ap-south-1"
    use_lockfile = true
    encrypt      = true
  }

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

locals {
  # Environment name always comes from the current workspace
  env = terraform.workspace
}
