# sensitive = true hides the value in plan/apply output.
# It does NOT encrypt it: the value is still stored in the state file.
variable "api_key" {
  description = "An API key supplied at run time (never put it in a .tfvars file in Git)"
  type        = string
  sensitive   = true
}

variable "secret_version" {
  description = "Increase this number to push a new password with the write-only argument"
  type        = number
  default     = 1
}
