variable "aws_region" {
  description = "AWS region where resources will be created"
  type        = string
  default     = "ap-south-1"
}

variable "key_name" {
  description = "Key pair base name"
  type        = string
  default     = "terraform-key"
}

variable "security_group_name" {
  description = "Security group base name"
  type        = string
  default     = "terraform-ec2-sg"
}

# No default on purpose - this value always comes from environments/<env>.tfvars
variable "instances" {
  description = "Map of instance name to instance type"
  type        = map(string)
}

# No default on purpose - the environment written in tfvars and the selected workspace
# must match, otherwise the plan fails (safety check).
variable "environment" {
  description = "Environment name (dev, stage, prod)"
  type        = string

  validation {
    condition     = contains(["dev", "stage", "prod"], var.environment)
    error_message = "environment must be one of: dev, stage, prod."
  }
}
