variable "aws_region" {
  type    = string
  default = "ap-south-1"
}

variable "project" {
  description = "Project name used in names and tags"
  type        = string
  default     = "Shop App"
}

variable "environment" {
  type    = string
  default = "dev"

  validation {
    condition     = contains(["dev", "stage", "prod"], var.environment)
    error_message = "environment must be dev, stage or prod."
  }
}

# A list of objects: one entry per firewall rule
variable "ingress_rules" {
  description = "Inbound rules for the web security group"
  type = list(object({
    port        = number
    description = string
    cidr_blocks = list(string)
  }))
  default = [
    { port = 22, description = "SSH (lab only - use your IP/32)", cidr_blocks = ["0.0.0.0/0"] },
    { port = 80, description = "HTTP", cidr_blocks = ["0.0.0.0/0"] },
    { port = 443, description = "HTTPS", cidr_blocks = ["0.0.0.0/0"] },
  ]
}

# A map: instance size per environment
variable "instance_sizes" {
  type = map(string)
  default = {
    dev   = "t3.micro"
    stage = "t3.small"
    prod  = "t3.medium"
  }
}

variable "team_members" {
  type    = list(string)
  default = ["asha", "ravi", "Meena", "ravi"]
}
