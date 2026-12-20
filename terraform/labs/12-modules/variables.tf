variable "aws_region" {
  type    = string
  default = "ap-south-1"
}

variable "environment" {
  type    = string
  default = "dev"
}

variable "shop_servers" {
  type = map(object({
    instance_type = string
    message       = string
  }))
  default = {
    web1 = { instance_type = "t3.micro", message = "Shop server 1" }
    web2 = { instance_type = "t3.micro", message = "Shop server 2" }
  }
}
