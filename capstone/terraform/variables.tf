variable "region" {
  type    = string
  default = "ap-south-1"
}

variable "project" {
  description = "Used in names and the Project tag (the Ansible dynamic inventory filters on it)"
  type        = string
  default     = "iac-capstone"
}

variable "vpc_cidr" {
  type    = string
  default = "10.30.0.0/16"
}

variable "web_count" {
  description = "Number of web servers (spread over the public subnets)"
  type        = number
  default     = 2

  validation {
    condition     = var.web_count >= 1 && var.web_count <= 4
    error_message = "web_count must be between 1 and 4."
  }
}

variable "instance_type" {
  type    = string
  default = "t3.micro"
}

variable "admin_cidr" {
  description = "The ONLY address allowed to SSH to the web servers: the public IP of the machine that runs Ansible, as x.x.x.x/32"
  type        = string

  validation {
    condition     = can(cidrhost(var.admin_cidr, 0)) && var.admin_cidr != "0.0.0.0/0"
    error_message = "admin_cidr must be a valid CIDR such as 49.36.10.20/32, and not 0.0.0.0/0."
  }
}

variable "public_key_path" {
  description = "SSH public key that is installed on the web servers"
  type        = string
  default     = "~/.ssh/capstone-key.pub"
}

variable "private_key_path" {
  description = "Matching private key – only written into the Ansible inventory, never uploaded"
  type        = string
  default     = "~/.ssh/capstone-key"
}
