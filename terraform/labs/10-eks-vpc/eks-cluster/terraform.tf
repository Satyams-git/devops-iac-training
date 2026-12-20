terraform {
  required_version = ">= 1.10.0"

  backend "s3" {
    bucket       = "eks-tf-state-yourname-2026" # SAME name as in backend-bootstrap
    key          = "eks/cluster/terraform.tfstate"
    region       = "ap-south-1"
    use_lockfile = true
    encrypt      = true
  }

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0" # EKS module v21 requires AWS provider 6.x
    }
  }
}
