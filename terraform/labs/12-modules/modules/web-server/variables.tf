variable "name" {
  description = "Name of this web server (used in resource names and tags)"
  type        = string
}

variable "environment" {
  description = "dev, stage or prod"
  type        = string
}

variable "instance_type" {
  description = "EC2 instance type"
  type        = string
  default     = "t3.micro"
}

variable "subnet_id" {
  description = "Subnet to launch in. null = a default subnet of the default VPC"
  type        = string
  default     = null
}

variable "allowed_http_cidrs" {
  description = "Who may open the website"
  type        = list(string)
  default     = ["0.0.0.0/0"]
}

variable "page_message" {
  description = "Text shown on the web page"
  type        = string
  default     = "Hello from a Terraform module"
}

variable "tags" {
  description = "Extra tags for every resource"
  type        = map(string)
  default     = {}
}
