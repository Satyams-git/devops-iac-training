# PROJECT 2 – app team: builds servers INSIDE the network team's VPC.
terraform {
  required_version = ">= 1.10.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }
}

# Default provider: Mumbai
provider "aws" {
  region = "ap-south-1"
}

# Second provider with an ALIAS: N. Virginia
provider "aws" {
  alias  = "virginia"
  region = "us-east-1"
}
