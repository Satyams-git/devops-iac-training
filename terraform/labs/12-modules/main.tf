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
  region = var.aws_region
}

# Call 1: a single server
module "blog" {
  source = "./modules/web-server"

  name         = "blog"
  environment  = var.environment
  page_message = "This is the blog server"
}

# Call 2: the SAME module, several times, with for_each
module "shop" {
  source   = "./modules/web-server"
  for_each = var.shop_servers

  name          = "shop-${each.key}"
  environment   = var.environment
  instance_type = each.value.instance_type
  page_message  = each.value.message
  tags          = { Team = "shop" }
}
