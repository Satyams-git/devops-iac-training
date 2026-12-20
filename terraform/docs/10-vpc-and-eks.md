# Module 10 – AWS VPC and EKS (Console + Terraform Modules)

**Goal:** understand how a VPC and an EKS (Kubernetes) cluster fit together, build them once by hand in the Console, then build the same thing with Terraform community modules, deploy a test app, and clean up safely.

**Lab code:** [`labs/10-eks-vpc`](../labs/10-eks-vpc) – `backend-bootstrap/` (state bucket) and `eks-cluster/` (VPC + EKS).

> ## 💰 Cost warning – read before you start
> This lab is **not free**. While it runs you pay for:
> - the EKS control plane: **$0.10 per hour** per cluster in standard support (much more on an old version in extended support)
> - the NAT Gateway: hourly + per GB of data
> - 2 × `t3.medium` worker nodes
> - the Load Balancer created by the test app
> - a little CloudWatch Logs (control-plane logs)
>
> Clean up **the same day** (Step 7). A cluster forgotten for a weekend becomes a real bill.

---

## Part 1 – Theory

### 1. What is a VPC?

A **VPC (Virtual Private Cloud)** is your own isolated private network inside AWS. Your IP range, subnets, firewalls, gateways, load balancers, servers, Kubernetes nodes and databases all live inside it. Nothing reaches it from the internet unless you allow it.

For a DevOps engineer the VPC is the foundation of almost everything: Jenkins on EC2, Kubernetes/EKS, private CI/CD runners, load balancers, microservices.

### 2. VPC building blocks

| Component | What it is |
|---|---|
| **CIDR block** | The VPC's private IP range, for example `10.0.0.0/16` |
| **Subnet** | A slice of that range inside **one** Availability Zone |
| **Public subnet** | Its route table sends `0.0.0.0/0` to the Internet Gateway |
| **Private subnet** | No direct route from the internet; outbound goes through NAT |
| **Internet Gateway (IGW)** | The VPC's door to the internet |
| **NAT Gateway** | Lets private machines reach the internet (outbound only) |
| **Route table** | Rules that decide where traffic goes |
| **Security group** | Stateful firewall on each network interface (instance level) |
| **Network ACL** | Stateless firewall on the subnet level |

#### CIDR in 60 seconds

An IPv4 address has 4 numbers of 8 bits each (each number is 0–255). The `/n` says how many leading bits are **fixed**; the rest are free for hosts. Total addresses = **2^(32 − n)**.

| CIDR | Fixed part | Addresses | Used for |
|---|---|---|---|
| `10.0.0.0/16` | `10.0` | 65,536 | The whole VPC (largest AWS allows) |
| `10.0.0.0/20` | 20 bits | 4,096 | Large EKS subnets in production |
| `10.0.1.0/24` | `10.0.1` | 256 | The lab's subnets |
| `/28` | 28 bits | 16 | Smallest subnet AWS allows |

AWS keeps **5 addresses in every subnet**: the network address (`.0`), the VPC router (`.1`), DNS (`.2`), one reserved for future use (`.3`) and the broadcast address (`.255`). A `/24` therefore gives you **251** usable addresses.

The private ranges are `10.0.0.0/8`, `172.16.0.0/12` and `192.168.0.0/16`. EKS needs a generous range because the VPC CNI gives **every pod a real VPC IP address**.

#### Route tables decide "public" vs "private"

| Route table | Routes | Result |
|---|---|---|
| `public-rt` | `10.0.0.0/16 → local`, `0.0.0.0/0 → Internet Gateway` | Public subnet |
| `private-rt` | `10.0.0.0/16 → local`, `0.0.0.0/0 → NAT Gateway` | Private subnet |

`0.0.0.0/0` means "every address" (the default route). When two routes match, the **most specific** (longest prefix) wins, so traffic to `10.0.x.x` always stays local.

> Do not put the Internet Gateway route in the VPC's **main** route table. Any new subnet without an explicit association uses the main table and would silently become public.

### 3. What is EKS?

**Amazon EKS (Elastic Kubernetes Service)** is managed Kubernetes. Kubernetes automates containers: deployment, scaling, self-healing, load balancing and rolling updates.

| Part | Who runs it | Contents |
|---|---|---|
| **Control plane** | AWS (in an AWS-owned VPC, across several AZs) | kube-apiserver, etcd, scheduler, controller-manager |
| **Worker nodes** | You (EC2 in your private subnets) | kubelet, kube-proxy, VPC CNI, your pods |

You configure: the VPC and subnets, node groups, IAM and cluster access, networking and security groups.

**Key EKS concepts**

- **Managed node group:** AWS runs the Auto Scaling group, replaces unhealthy nodes and does rolling updates. (A newer option, **EKS Auto Mode**, also manages the nodes; this lab uses managed node groups so the concepts stay visible.)
- **Node OS:** use **Amazon Linux 2023** (or Bottlerocket). Amazon Linux 2 EKS AMIs reached end of support on 26 November 2025 and do not exist for Kubernetes 1.33+.
- **VPC CNI:** every pod gets a real VPC IP; load balancers can send traffic straight to pod IPs.
- **Add-ons:** CoreDNS (cluster DNS), kube-proxy (Service routing), VPC CNI (pod networking), EKS Pod Identity Agent (AWS permissions for pods).
- **AWS permissions for pods:** **IRSA** (via an OIDC provider, older and widely used) or **EKS Pod Identity** (newer and simpler, recommended for new projects).
- **Cluster access:** **access entries** decide who can use `kubectl`. The old `aws-auth` ConfigMap method is deprecated.
- **Versions:** each Kubernetes version has **14 months standard support**, then **12 months extended support** at a much higher hourly price, then AWS upgrades the cluster automatically. Always create clusters on a current standard-support version:

```bash
aws eks describe-cluster-versions --region ap-south-1 \
  --query "clusterVersions[].[clusterVersion,status]" --output table
```

This lab uses **1.36** (standard support until August 2027).

### 4. How VPC and EKS fit together

```mermaid
flowchart TB
    User((Users)) -->|HTTP| LB
    Dev((You: kubectl)) -->|HTTPS 443| API
    subgraph AWSVPC["AWS-managed VPC"]
      API[API server] --- ETCD[(etcd)]
      API --- SCH[scheduler / controllers]
    end
    subgraph VPC["Your VPC 10.0.0.0/16 (3 AZs)"]
      IGW[Internet Gateway]
      subgraph PUB["Public subnets 10.0.1-3.0/24"]
        LB[Load Balancer]
        NAT[NAT Gateway]
      end
      subgraph PRIV["Private subnets 10.0.11-13.0/24"]
        N1[Worker node 1<br/>pods]
        N2[Worker node 2<br/>pods]
      end
    end
    IGW --- LB
    LB --> N1 & N2
    N1 & N2 -->|image pulls| NAT --> IGW
    API -.->|ENIs in your private subnets| N1 & N2
```

- EKS needs subnets in **at least 2 Availability Zones**.
- Worker nodes go in **private** subnets.
- Public subnets hold internet-facing load balancers; they are tagged `kubernetes.io/role/elb = 1` so Kubernetes knows where to put them. Private subnets get `kubernetes.io/role/internal-elb = 1`.
- The NAT Gateway gives private nodes outbound internet (for example to pull images). **Without NAT, nodes cannot join the cluster.**
- The control plane talks to your nodes through network interfaces (ENIs) it places in your private subnets.

**Typical delivery flow:** developer pushes code → CI builds an image → image goes to ECR → CD (or Argo CD) deploys to EKS → scheduler places pods on nodes → the load balancer sends users to the pods.

---

## Part 2 – Hands-on A: build it in the AWS Console

Build it once by hand to see every piece, then delete it before Part 3 (running both doubles the cost).

### A. VPC

VPC → **Your VPCs → Create VPC** → *VPC only* → Name `dev-vpc` → IPv4 CIDR `10.0.0.0/16` → Tenancy *Default* → **Create VPC**.

(The *VPC and more* option creates everything in one click; do it manually the first time.)

### B. Subnets

**Subnets → Create subnet** → VPC `dev-vpc`. Use *Add new subnet* to add all six:

| Name | AZ | CIDR |
|---|---|---|
| public-subnet-1a | ap-south-1a | 10.0.1.0/24 |
| public-subnet-1b | ap-south-1b | 10.0.2.0/24 |
| public-subnet-1c | ap-south-1c | 10.0.3.0/24 |
| private-subnet-1a | ap-south-1a | 10.0.11.0/24 |
| private-subnet-1b | ap-south-1b | 10.0.12.0/24 |
| private-subnet-1c | ap-south-1c | 10.0.13.0/24 |

Tags: on each public subnet `kubernetes.io/role/elb = 1`; on each private subnet `kubernetes.io/role/internal-elb = 1`.

### C. Internet Gateway

**Internet Gateways → Create** → `dev-igw` → **Actions → Attach to VPC** → `dev-vpc`.

### D. NAT Gateway

**NAT Gateways → Create** → Name `dev-nat` → Subnet **public-subnet-1a** → Connectivity *Public* → **Allocate Elastic IP** → Create. It takes 2–3 minutes.

### E. Route tables

- `public-rt`: route `0.0.0.0/0 → dev-igw`; associate the three public subnets.
- `private-rt`: route `0.0.0.0/0 → dev-nat`; associate the three private subnets.

### F. IAM roles

- **Cluster role:** IAM → Roles → Create → AWS service → **EKS → EKS - Cluster** → `AmazonEKSClusterPolicy` → name `eks-cluster-role`.
- **Node role:** AWS service → **EC2** → attach `AmazonEKSWorkerNodePolicy`, `AmazonEC2ContainerRegistryReadOnly`, `AmazonEKS_CNI_Policy` → name `eks-node-role`.

### G. EKS cluster

EKS → **Create cluster** → **Custom configuration** with **EKS Auto Mode off**:

- Name `dev-eks-cluster`, version: latest standard support (for example 1.36), cluster role `eks-cluster-role`
- Cluster access: *Allow cluster administrator access* **on**; authentication mode **EKS API**
- Networking: VPC `dev-vpc`, all six subnets, endpoint access **Public and private**
- Add-ons: CoreDNS, kube-proxy, Amazon VPC CNI, EKS Pod Identity Agent
- Create – takes 10–15 minutes

### H. Node group

When the cluster is **Active**: Compute → **Add node group** → `worker-nodes`, role `eks-node-role`, AMI **Amazon Linux 2023 (x86_64) Standard**, On-Demand `t3.medium`, min 2 / max 3 / desired 2, **private subnets only**.

### I. Test with kubectl

```bash
aws eks update-kubeconfig --name dev-eks-cluster --region ap-south-1
kubectl get nodes                       # 2 nodes Ready
kubectl create deployment web --image=nginx
kubectl scale deployment web --replicas=3
kubectl expose deployment web --type=LoadBalancer --port=80
kubectl get svc                         # EXTERNAL-IP after 1–3 minutes
```

Open `http://<EXTERNAL-IP>` in a browser.

### J. Cleanup (in this order)

1. `kubectl delete svc web` and `kubectl delete deployment web` – the load balancer must go first, or the VPC cannot be deleted
2. Delete the node group (wait)
3. Delete the cluster
4. Delete the NAT Gateway, then **release** its Elastic IP
5. Delete the VPC (subnets, route tables and IGW go with it)
6. Delete the IAM roles if you no longer need them

---

## Part 3 – Hands-on B: Terraform with modules

We build the same VPC and EKS with two community modules that already follow AWS best practices:

- [`terraform-aws-modules/vpc/aws`](https://registry.terraform.io/modules/terraform-aws-modules/vpc/aws) **v6**
- [`terraform-aws-modules/eks/aws`](https://registry.terraform.io/modules/terraform-aws-modules/eks/aws) **v21**

Inside, they create `aws_vpc`, subnets, gateways, route tables, `aws_eks_cluster`, node groups, IAM roles, security groups, a KMS key and more – about **60 resources** from two short files. Both need AWS provider **6.x**; current EKS module releases need **6.59 or newer** (a fresh `terraform init` picks the latest 6.x).

### Before you start (one-time checks)

```bash
export AWS_PAGER=""
terraform version                      # 1.10+
kubectl version --client
aws sts get-caller-identity
aws eks list-clusters --region ap-south-1     # must not be AccessDenied
aws ec2 describe-addresses --region ap-south-1 --query 'length(Addresses)'
aws service-quotas get-service-quota --service-code ec2 --quota-code L-0263D0A3 \
  --region ap-south-1 --query 'Quota.Value'
```

| Check | Why |
|---|---|
| IAM permissions | The EKS module creates IAM roles, an OIDC provider, a KMS key and log groups. A training user needs broad rights (for example `AdministratorAccess` **temporarily**; remove it after the lab) |
| Elastic IPs in use < quota | The NAT Gateway needs **one** Elastic IP. The default quota is **5 per region**. If 5 are already used, apply fails with `AddressLimitExceeded`, NAT is not created, and nodes fail with `NodeCreationFailure` |

**Raising the Elastic IP quota** (do it at least a day before you need the cluster):

```bash
aws service-quotas request-service-quota-increase --service-code ec2 \
  --quota-code L-0263D0A3 --desired-value 10 --region ap-south-1

aws service-quotas list-requested-service-quota-change-history --service-code ec2 --region ap-south-1 \
  --query 'RequestedQuotas[?QuotaCode==`L-0263D0A3`].[Status,DesiredValue,Created]' --output table
```

Status goes `PENDING` → `APPROVED` (often minutes, sometimes a support case and a day). Never release Elastic IPs you did not create – they may belong to production servers.

### Folder structure

```
10-eks-vpc/
├── backend-bootstrap/
│   ├── terraform.tf
│   └── main.tf          # S3 state bucket
└── eks-cluster/
    ├── terraform.tf     # versions + backend "s3"
    ├── provider.tf
    ├── variables.tf
    ├── vpc.tf
    ├── eks.tf
    └── outputs.tf
```

### Step 1 – State bucket (`backend-bootstrap/`)

`main.tf` (change `yourname`):

```hcl
provider "aws" {
  region = "ap-south-1"
}

resource "aws_s3_bucket" "tf_state" {
  bucket        = "eks-tf-state-yourname-2026" # CHANGE "yourname": S3 bucket names are globally unique
  force_destroy = true                         # lab cleanup: deletes all object versions too
}

resource "aws_s3_bucket_versioning" "tf_state_versioning" {
  bucket = aws_s3_bucket.tf_state.id
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "tf_state_enc" {
  bucket = aws_s3_bucket.tf_state.id
  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

resource "aws_s3_bucket_public_access_block" "tf_state_block" {
  bucket                  = aws_s3_bucket.tf_state.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}
```

```bash
cd backend-bootstrap
terraform init
terraform apply                 # Apply complete! Resources: 4 added
aws s3 ls | grep eks-tf-state
```

### Step 2 – The cluster project (`eks-cluster/`)

`terraform.tf` – same bucket name as Step 1:

```hcl
terraform {
  required_version = ">= 1.10.0"

  backend "s3" {
    bucket       = "eks-tf-state-yourname-2026" # SAME name as in backend-bootstrap
    key          = "eks/cluster/terraform.tfstate"
    region       = "ap-south-1"
    use_lockfile = true
    encrypt      = true
  }

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }
}
```

`variables.tf`:

```hcl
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

# Always use a version in standard support.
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
    capacity_type = "ON_DEMAND" # SPOT nodes can disappear mid-lab
  }
}
```

`vpc.tf`:

```hcl
module "vpc" {
  source  = "terraform-aws-modules/vpc/aws"
  version = "~> 6.0"

  name = var.vpc_name
  cidr = "10.0.0.0/16"

  azs             = ["ap-south-1a", "ap-south-1b", "ap-south-1c"]
  public_subnets  = ["10.0.1.0/24", "10.0.2.0/24", "10.0.3.0/24"]
  private_subnets = ["10.0.11.0/24", "10.0.12.0/24", "10.0.13.0/24"]

  enable_nat_gateway = true
  single_nat_gateway = true # one NAT to save cost in training

  public_subnet_tags  = { "kubernetes.io/role/elb" = 1 }
  private_subnet_tags = { "kubernetes.io/role/internal-elb" = 1 }

  tags = {
    Name      = var.vpc_name
    ManagedBy = "terraform"
  }
}
```

The **order** of the lists matters: the first public and first private subnet go to the first AZ, and so on.

`eks.tf`:

```hcl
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
  endpoint_public_access_cidrs = ["0.0.0.0/0"] # Lab only. In a real project use your own IP/32.

  # Only EKS access entries decide who can run kubectl.
  # The old aws-auth ConfigMap method is switched off.
  authentication_mode = "API"

  # The identity running terraform apply gets cluster admin access.
  enable_cluster_creator_admin_permissions = true

  addons = {
    coredns                = {}
    eks-pod-identity-agent = { before_compute = true }
    kube-proxy             = {}
    vpc-cni                = { before_compute = true } # networking ready before nodes join
  }

  eks_managed_node_groups = {
    workers = {
      ami_type       = "AL2023_x86_64_STANDARD"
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
```

`outputs.tf`:

```hcl
output "cluster_name" {
  value = module.eks.cluster_name
}

output "cluster_endpoint" {
  value = module.eks.cluster_endpoint
}

output "cluster_security_group_id" {
  value = module.eks.cluster_security_group_id
}

output "kubeconfig_command" {
  description = "Run this command after apply"
  value       = "aws eks update-kubeconfig --region ${var.region} --name ${module.eks.cluster_name}"
}
```

> Do not use `module.eks.cluster_id`: it only has a value for EKS on Outposts and is `null` for normal clusters, which leaves the kubeconfig command empty.

### Step 3 – The important lines explained

| Line | Meaning |
|---|---|
| `name`, `kubernetes_version` | Cluster name and version – **v21 names** (v20 used `cluster_name`, `cluster_version`) |
| `subnet_ids = module.vpc.private_subnets` | Nodes in private subnets; module outputs connect the two files and tell Terraform to build the VPC first |
| `enable_irsa = true` | Creates the OIDC provider for IRSA |
| `endpoint_public_access = true` | Lets `kubectl` work from your machine (**default is false** in v21) |
| `authentication_mode = "API"` | Access only through access entries (module default is `API_AND_CONFIG_MAP`); the Console shows "EKS API" |
| `enable_cluster_creator_admin_permissions` | Whoever runs apply becomes cluster admin – no hard-coded ARNs |
| `before_compute = true` | VPC CNI and Pod Identity Agent are installed **before** nodes, otherwise nodes can stay NotReady |
| `ami_type = "AL2023_x86_64_STANDARD"` | Amazon Linux 2023 nodes |
| `desired_size` | Used at creation only; later changes are ignored (so an autoscaler can own it) |
| `single_nat_gateway = true` | One NAT – cheap. Production: `one_nat_gateway_per_az = true` |

### Step 4 – Deploy (15–20 minutes)

```bash
cd ../eks-cluster
terraform init                       # backend + both modules + providers
terraform validate
terraform plan -out=plan.tfplan      # expect "Plan: 60+ to add, 0 to change, 0 to destroy"
terraform apply plan.tfplan
```

- `plan -out` saves the reviewed plan; `apply plan.tfplan` executes **exactly** that plan and does not ask "yes".
- Do **not** press Ctrl+C during apply: the state lock stays and resources are left half-built.
- To keep a log of the run: `terraform apply -no-color plan.tfplan 2>&1 | tee apply.log`

What you will see: VPC, subnets, IGW, Elastic IP, NAT (1–2 min) → IAM roles, KMS key, log group → `aws_eks_cluster ... Still creating...` (8–12 min) → add-ons and node group (3–5 min). At the end:

```
Apply complete! Resources: 6x added, 0 changed, 0 destroyed.

Outputs:
cluster_endpoint = "https://XXXX.gr7.ap-south-1.eks.amazonaws.com"
cluster_name = "demo-eks-cluster"
kubeconfig_command = "aws eks update-kubeconfig --region ap-south-1 --name demo-eks-cluster"
```

While it runs, look at the Console: VPC → *Resource map*, Subnets (*Available IPs*), NAT gateways, EKS → Clusters (*Creating* → *Active*).

### Step 5 – Connect kubectl

```bash
aws eks update-kubeconfig --region ap-south-1 --name demo-eks-cluster
kubectl get nodes -o wide
kubectl get pods -n kube-system
```

Expected: 2 nodes `Ready`, version `v1.36.x`, OS Amazon Linux 2023, **INTERNAL-IP in 10.0.11.x / 10.0.12.x / 10.0.13.x** (private subnets) and **no EXTERNAL-IP**. In `kube-system`: `aws-node`, `kube-proxy`, `eks-pod-identity-agent` (one per node) and 2 `coredns` pods, all `Running`.

### Step 6 – Deploy a test app

```bash
kubectl create deployment demo --image=nginx
kubectl scale deployment demo --replicas=3
kubectl get pods -o wide          # pod IPs are real VPC IPs (10.0.1x.x)
kubectl expose deployment demo --type=LoadBalancer --port=80
kubectl get svc demo -w           # wait for EXTERNAL-IP, then Ctrl+C
curl -s http://<EXTERNAL-IP> | grep -i title   # <title>Welcome to nginx!</title>
```

DNS for a new load balancer can take 1–3 minutes. In the browser use `http://` (not `https://`).

> Without the **AWS Load Balancer Controller**, EKS's legacy cloud provider creates a **Classic Load Balancer** for `type=LoadBalancer`. Fine for this lab. In production you install the AWS Load Balancer Controller, which creates Network Load Balancers for Services and Application Load Balancers for Ingress.

### Step 7 – Cleanup (order matters)

**1. Delete the Kubernetes load balancer first.** Kubernetes created it, so Terraform does not know about it; if it remains, `terraform destroy` cannot delete the subnets (`DependencyViolation`).

```bash
kubectl delete svc demo
kubectl delete deployment demo
sleep 60
aws elb describe-load-balancers --region ap-south-1 --query 'LoadBalancerDescriptions[].LoadBalancerName'
```

**2. Destroy the cluster and VPC (10–15 minutes):**

```bash
cd eks-cluster
terraform destroy
```

**3. Destroy the state bucket:**

```bash
cd ../backend-bootstrap
terraform destroy
```

**4. Verify nothing is left:**

```bash
aws eks list-clusters --region ap-south-1                                 # []
aws ec2 describe-vpcs --region ap-south-1 --filters Name=tag:Name,Values=demo-eks-vpc --query 'Vpcs[].VpcId'   # []
aws ec2 describe-nat-gateways --region ap-south-1 --filter Name=state,Values=available --query 'length(NatGateways)'
aws s3 ls | grep eks-tf-state                                             # nothing
kubectl config delete-context arn:aws:eks:ap-south-1:<ACCOUNT_ID>:cluster/demo-eks-cluster
```

The KMS key the module created goes to **Pending deletion** (30 days) – that is normal. Remove any temporary admin permissions from your IAM user.

---

## Part 4 – Troubleshooting

| Error | Cause | Fix |
|---|---|---|
| Console: `You are not allowed to pass the role ... AWSServiceRoleForAmazonEKS` | The service-linked role was picked as the cluster role | Create and pick `eks-cluster-role` (EKS - Cluster use case) |
| `AccessDeniedException ... eks:ListClusters` / `not authorized` | IAM user has no EKS permissions | Give the user the required permissions |
| `S3 bucket "..." does not exist` | Bootstrap not applied or names differ | Apply `backend-bootstrap`, match names, `terraform init` |
| `BucketAlreadyExists` / `BucketAlreadyOwnedByYou` | Name taken, or an old bucket outside any state | Change `yourname`; or delete the old empty bucket |
| `locked provider ... does not match configured version constraint >= 6.59.0` | Old `.terraform.lock.hcl` | `terraform init -upgrade` |
| `Unsupported argument "cluster_name"` | v20 example code with module v21 | Use `name`, `kubernetes_version`, `addons`, `endpoint_public_access` |
| `AddressLimitExceeded` creating `aws_eip.nat` | Region already uses all Elastic IPs (default 5) | Request a quota increase (see "Before you start"), then plan and apply again |
| Node group `CREATE_FAILED` / `NodeCreationFailure: Instances failed to join` | Usually no NAT → nodes cannot reach ECR/AWS APIs | Fix the NAT/EIP problem, then `terraform plan -out=plan.tfplan && terraform apply plan.tfplan`; Terraform replaces the failed (tainted) node group |
| `dial tcp ...:443: i/o timeout` | Public endpoint off or your IP not allowed | `endpoint_public_access = true`; check `endpoint_public_access_cidrs`; rerun `update-kubeconfig` |
| `You must be logged in to the server` | kubectl uses a different IAM identity than the one that created the cluster | `aws sts get-caller-identity`; add an `access_entries` entry for the other user (not for the creator – that causes `access entry already exists`) |
| Nodes `NotReady` | VPC CNI still starting | Wait 3–5 minutes; `kubectl get pods -n kube-system`, `kubectl describe node <name>` |
| `EXTERNAL-IP <pending>` for minutes | Public subnets missing the `elb` tag | Check `public_subnet_tags`; `kubectl describe svc demo` |
| `curl` prints nothing / `Could not resolve host` | DNS or health checks not ready | Wait 1–3 minutes; `curl -sv` shows the real error |
| `DependencyViolation` deleting a subnet | The Kubernetes load balancer still exists | `kubectl delete svc demo`, or delete the ELB in EC2 → Load Balancers, then destroy again |
| `Error acquiring the state lock` after a Ctrl+C | Interrupted run left the lock | Ensure nobody else runs, then `terraform force-unlock <ID>` |

Example: giving another IAM user admin access (not the cluster creator):

```hcl
access_entries = {
  teammate = {
    principal_arn = "arn:aws:iam::<ACCOUNT_ID>:user/<USER_NAME>"
    policy_associations = {
      admin = {
        policy_arn   = "arn:aws:eks::aws:cluster-access-policy/AmazonEKSClusterAdminPolicy"
        access_scope = { type = "cluster" }
      }
    }
  }
}
```

---

## Command cheat sheet

```bash
# AWS
aws eks describe-cluster-versions --region ap-south-1
aws eks list-clusters --region ap-south-1
aws eks update-kubeconfig --region ap-south-1 --name demo-eks-cluster

# Terraform
terraform init | terraform init -upgrade
terraform plan -out=plan.tfplan
terraform apply plan.tfplan
terraform output
terraform destroy

# kubectl
kubectl get nodes -o wide
kubectl get pods -A
kubectl get svc
kubectl describe node <name>
kubectl logs <pod>
kubectl delete svc demo && kubectl delete deployment demo
```

---

## Practice questions

1. How many usable addresses does a `/24` subnet give you in AWS, and why not 256?
2. What makes a subnet "public"? Is the subnet's IP range public?
3. Why do EKS worker nodes need a NAT Gateway, and what happens without one?
4. Which parts of Kubernetes does AWS run in EKS, and which do you run?
5. What do the subnet tags `kubernetes.io/role/elb` and `kubernetes.io/role/internal-elb` do?
6. Why is `before_compute = true` set on the VPC CNI add-on?
7. What does `authentication_mode = "API"` change compared with the module default?
8. Why must `kubectl delete svc demo` run before `terraform destroy`?
9. Your apply fails with `AddressLimitExceeded`. What exactly do you do next?
10. Why should a new cluster use a Kubernetes version in standard support?
11. What is the difference between IRSA and EKS Pod Identity?
12. What would you change for production: NAT, endpoint access, node capacity, load balancers?
