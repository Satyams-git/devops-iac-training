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

# EC2 Instance Type
variable "instance_type" {
  description = "EC2 instance type (t3.micro is free tier eligible)"
  type        = string
  default     = "t3.micro"
}

# Instance Count (used by the count meta-argument)
variable "instance_count" {
  description = "Number of EC2 instances to create"
  type        = number
  default     = 3
}
