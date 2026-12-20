# Step 1: Declare the provider (the local provider works with the local file system)
terraform {
  required_providers {
    local = {
      source  = "hashicorp/local"
      version = "~> 2.5"
    }
  }
}

# Step 2: Local file resource
resource "local_file" "example" {
  filename = "new.txt"
  content  = "We are now Learning Terraform IaC."
}
