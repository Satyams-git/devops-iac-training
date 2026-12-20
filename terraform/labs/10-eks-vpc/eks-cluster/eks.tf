module "eks" {
  source  = "terraform-aws-modules/eks/aws"
  version = "~> 21.0"

  name               = var.cluster_name
  kubernetes_version = var.kubernetes_version

  vpc_id     = module.vpc.vpc_id
  subnet_ids = module.vpc.private_subnets

  enable_irsa = true

  endpoint_public_access       = true
  endpoint_private_access      = true
  endpoint_public_access_cidrs = ["0.0.0.0/0"] # For the lab only. In a real project use your own IP/32.

  # Only EKS access entries decide who can run kubectl.
  # The old aws-auth ConfigMap method is switched off.
  authentication_mode = "API"

  # The identity running terraform apply (your IAM user or role)
  # gets cluster admin access. Nothing needs to be hardcoded.
  enable_cluster_creator_admin_permissions = true

  addons = {
    coredns = {}
    eks-pod-identity-agent = {
      before_compute = true
    }
    kube-proxy = {}
    vpc-cni = {
      before_compute = true # networking is ready before the nodes are created
    }
  }

  eks_managed_node_groups = {
    workers = {
      ami_type       = "AL2023_x86_64_STANDARD" # Amazon Linux 2023 (AL2 is no longer supported)
      instance_types = [var.node_group.instance_type]
      min_size       = var.node_group.min_size
      max_size       = var.node_group.max_size
      desired_size   = var.node_group.desired_size
      capacity_type  = var.node_group.capacity_type
    }
  }

  tags = {
    Environment = "dev"
    ManagedBy   = "terraform"
  }
}
