variable "region" {
  description = "AWS region"
  type        = string
  default     = "ap-south-1"
}

variable "public_key_path" {
  description = "Full path of your SSH PUBLIC key (use / even on Windows)"
  type        = string
}

variable "key_name" {
  description = "Key pair name in AWS"
  type        = string
  default     = "ansible-key"
}

variable "instance_type" {
  description = "EC2 instance type (Free Tier eligible)"
  type        = string
  default     = "t3.micro"
}

variable "ssh_cidr" {
  description = "Who may SSH to the master. Best: your IP/32. Lab: 0.0.0.0/0"
  type        = string
  default     = "0.0.0.0/0"
}
