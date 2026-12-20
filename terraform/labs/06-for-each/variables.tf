# AWS Region
variable "aws_region" {
  description = "AWS region where resources will be created"
  type        = string
  default     = "ap-south-1"
}

# Key Pair Name
variable "key_name" {
  description = "Key pair name for EC2 login"
  type        = string
  default     = "terraform-key"
}

# Security Group Name
variable "security_group_name" {
  description = "Name of the security group"
  type        = string
  default     = "terraform-ec2-sg"
}

# Map variable for for_each: instance name => instance type
variable "instances" {
  description = "Map of instance name => instance_type"
  type        = map(string)
  default = {
    "Test-instance-1-micro" = "t3.micro"
    "Test-instance-2-small" = "t3.small"
  }
}
