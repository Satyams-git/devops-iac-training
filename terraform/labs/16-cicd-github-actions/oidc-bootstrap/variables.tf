variable "aws_region" {
  type    = string
  default = "ap-south-1"
}

variable "github_owner" {
  description = "Your GitHub user or organization name"
  type        = string
}

variable "github_repo" {
  description = "Repository name (without the owner)"
  type        = string
}

variable "your_name" {
  description = "Used in the state bucket name (lower case, no spaces)"
  type        = string
}

variable "create_oidc_provider" {
  description = "false if the account already has the token.actions.githubusercontent.com provider"
  type        = bool
  default     = true
}
