variable "region" {
  type    = string
  default = "ap-south-1"
}

variable "cluster_name" {
  type    = string
  default = "demo-eks-cluster"
}

variable "vpc_name" {
  type    = string
  default = "demo-eks-vpc"
}

# Always use a version that is in "standard support".
# Check: aws eks describe-cluster-versions --region ap-south-1
variable "kubernetes_version" {
  type    = string
  default = "1.36"
}

variable "node_group" {
  type = object({
    instance_type = string
    min_size      = number
    max_size      = number
    desired_size  = number
    capacity_type = string
  })

  default = {
    instance_type = "t3.medium"
    min_size      = 2
    max_size      = 3
    desired_size  = 2
    capacity_type = "ON_DEMAND"
  }
}
