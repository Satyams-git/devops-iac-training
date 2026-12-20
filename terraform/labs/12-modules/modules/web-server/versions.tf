# A module declares which providers it needs, but it never configures them.
# The root module passes its configured provider in automatically.
terraform {
  required_version = ">= 1.10.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 6.0"
    }
  }
}
