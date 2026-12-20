# ---------- terraform_remote_state: read the OTHER project's outputs ----------
data "terraform_remote_state" "network" {
  backend = "local"
  config = {
    path = "../network/terraform.tfstate"
  }

  # With an S3 backend it would be:
  # backend = "s3"
  # config = {
  #   bucket = "tf-state-yourname-2026"
  #   key    = "network/terraform.tfstate"
  #   region = "ap-south-1"
  # }
}

# ---------- Data sources: read things that already exist in AWS ----------
data "aws_caller_identity" "current" {}

data "aws_region" "current" {}

data "aws_ami" "ubuntu" {
  most_recent = true
  owners      = ["099720109477"]

  filter {
    name   = "name"
    values = ["ubuntu/images/hvm-ssd-gp3/ubuntu-noble-24.04-amd64-server-*"]
  }
}

# Alternative to remote state: find the VPC by its tag
data "aws_vpc" "shared" {
  tags = {
    Name = "shared-vpc"
  }
}

locals {
  vpc_id     = data.terraform_remote_state.network.outputs.vpc_id
  subnet_ids = data.terraform_remote_state.network.outputs.public_subnet_ids
}
