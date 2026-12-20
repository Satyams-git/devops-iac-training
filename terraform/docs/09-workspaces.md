# Module 09 – Workspaces and Environments (dev / stage / prod)

**Goal:** deploy the same code as three separate environments, each with its own state, values and resource names, and add a safety check that stops the wrong values being applied to the wrong environment.

**Lab code:** [`labs/09-workspaces`](../labs/09-workspaces)

---

## Part 1 – Theory

### 1. What is a workspace?

A workspace is a **separate state** for the same code. Every folder starts with one workspace called `default`. When you create `dev`, `stage` and `prod`, Terraform keeps a different state file for each.

> Think of one house blueprint (the code) used to build three houses – small (dev), medium (stage), large (prod). Each house has its own register of what was built (the state). One code, several states.

| Backend | `default` workspace | `dev` workspace |
|---|---|---|
| Local | `terraform.tfstate` | `terraform.tfstate.d/dev/terraform.tfstate` |
| S3 (`key = "global/terraform.tfstate"`) | `global/terraform.tfstate` | `env:/dev/global/terraform.tfstate` |

Terraform creates the `env:/<workspace>/` prefix in S3 by itself.

### 2. Environments and tfvars

An **environment** is an isolated copy of the infrastructure with its own settings:

- **dev** – small and cheap, for developers
- **stage** – close to production, for testing
- **prod** – real traffic, full size

Environment values live in tfvars files: `environments/dev.tfvars`, `stage.tfvars`, `prod.tfvars`.

### 3. How they work together

| Piece | Decides | Example |
|---|---|---|
| Workspace | Which **state** is used | `terraform workspace select dev` |
| tfvars file | Which **values** are used | `-var-file="environments/dev.tfvars"` |
| `terraform.workspace` | The current workspace name inside the code | `terraform-key-dev` |
| `precondition` | Workspace and tfvars belong together | dev workspace + prod.tfvars → error |

```mermaid
flowchart LR
    subgraph code["One codebase"]
      M[main.tf<br/>locals.env = terraform.workspace]
      E[ec2.tf<br/>names use local.env]
    end
    D[dev.tfvars] --> code
    S[stage.tfvars] --> code
    P[prod.tfvars] --> code
    code --> SD[(env:/dev/...tfstate)]
    code --> SS[(env:/stage/...tfstate)]
    code --> SP[(env:/prod/...tfstate)]
```

In `main.tf`:

```hcl
locals {
  # The environment name always comes from the current workspace
  env = terraform.workspace
}
```

In `ec2.tf`, every name includes the environment, so the three environments can live in the same AWS account without name clashes:

```hcl
key_name = "${var.key_name}-${local.env}"            # terraform-key-dev
name     = "${var.security_group_name}-${local.env}" # terraform-ec2-sg-dev
Name     = "${each.key}-${local.env}"                # dev-micro-1-dev
```

**Safety check:** each tfvars file also says `environment = "dev"` (or stage/prod). A `precondition` compares it with the workspace. If you are in `prod` and pass `dev.tfvars`, the plan stops before anything is created.

> Older material used `env = var.environment != "" ? var.environment : terraform.workspace`, allowing the tfvars to "override" the workspace. That is risky: stage-named resources end up inside the dev state and nobody notices. Here the workspace is the single source of truth.

### 4. Why workspaces – and their limits

**Benefits:** one codebase for all environments, separate state per environment, safe experiments in dev, consistent code.

**Limits (common interview question):**

- All workspaces share **one backend** and **the same AWS credentials**. Strong isolation – for example production in a separate AWS account – needs separate folders/backends per environment, or a tool such as Terragrunt.
- Applying in the wrong workspace is a classic mistake. Always check `terraform workspace show`, and add guards such as the precondition and the `tf.sh` wrapper below.

---

## Part 2 – Quick demo with local state (10 minutes)

```bash
mkdir workspace-lab && cd workspace-lab
```

`main.tf`:

```hcl
terraform {
  required_version = ">= 1.10.0"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }
}

provider "aws" {
  region = "ap-south-1"
}
```

`ec2.tf`:

```hcl
data "aws_ami" "ubuntu" {
  most_recent = true
  owners      = ["099720109477"]
  filter {
    name   = "name"
    values = ["ubuntu/images/hvm-ssd-gp3/ubuntu-noble-24.04-amd64-server-*"]
  }
}

resource "aws_instance" "workspace_ec2" {
  ami           = data.aws_ami.ubuntu.id
  instance_type = "t3.micro"

  tags = {
    Name        = "Instance-${terraform.workspace}"
    Environment = terraform.workspace
  }
}
```

```bash
terraform init
terraform workspace list          # * default
terraform workspace new dev       # creates AND selects dev
terraform apply                   # creates Instance-dev
terraform workspace new prod
terraform apply                   # creates Instance-prod; dev is untouched
ls terraform.tfstate.d/           # dev  prod
terraform workspace select dev
terraform workspace show          # dev
```

**Cleanup – each workspace separately:**

```bash
terraform workspace select prod && terraform destroy
terraform workspace select dev  && terraform destroy
terraform workspace select default
terraform workspace delete prod
terraform workspace delete dev
```

> Destroy the resources **before** deleting a workspace. Terraform refuses to delete a workspace with resources unless you add `-force`, and with `-force` the resources stay in AWS, untracked and still billing.

---

## Part 3 – Full lab: S3 backend + tfvars + safety check

### Project structure

```
09-workspaces/
├── backend-infra/        # S3 bucket for the state (deploy first)
│   ├── terraform.tf
│   └── s3.tf
├── environments/
│   ├── dev.tfvars
│   ├── stage.tfvars
│   └── prod.tfvars
├── main.tf               # backend "s3" + locals.env
├── variables.tf
├── ec2.tf
├── webscript.sh
├── tf.sh                 # safe wrapper (optional, recommended)
└── mykey, mykey.pub      # you generate these
```

### Step 1 – Backend bucket

In `backend-infra/s3.tf` change `yourname` in the bucket name, then:

```bash
cd backend-infra
terraform init
terraform apply      # Apply complete! Resources: 3 added
cd ..
```

No DynamoDB table: Terraform 1.10+ locks with `use_lockfile = true` (Module 08).

### Step 2 – SSH key

```bash
ssh-keygen -t ed25519 -f mykey -N ""
```

Keep the name exactly `mykey`; `ec2.tf` reads `file("mykey.pub")`.

### Step 3 – The main files

`main.tf` – the backend bucket name must be **identical** to `backend-infra/s3.tf`:

```hcl
terraform {
  required_version = ">= 1.10.0"

  backend "s3" {
    bucket       = "tf-state-ws-yourname-2026" # SAME name as in backend-infra/s3.tf
    key          = "global/terraform.tfstate"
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

provider "aws" {
  region = var.aws_region
}

locals {
  env = terraform.workspace
}
```

`variables.tf` – `instances` and `environment` deliberately have **no default**, so nobody can apply without a tfvars file:

```hcl
variable "instances" {
  description = "Map of instance name to instance type"
  type        = map(string)
}

variable "environment" {
  description = "Environment name (dev, stage, prod)"
  type        = string

  validation {
    condition     = contains(["dev", "stage", "prod"], var.environment)
    error_message = "environment must be dev, stage or prod."
  }
}
```

`ec2.tf` – the key pair carries the safety check:

```hcl
resource "aws_key_pair" "my_key" {
  key_name   = "${var.key_name}-${local.env}"
  public_key = file("mykey.pub")

  lifecycle {
    # Prevents applying the wrong tfvars in the wrong workspace
    precondition {
      condition     = var.environment == terraform.workspace
      error_message = "Workspace and tfvars do not match! First run: terraform workspace select <env>, then pass the tfvars file of the same env."
    }
  }
}

resource "aws_instance" "my_ec2" {
  for_each = var.instances

  ami                    = data.aws_ami.ubuntu.id
  instance_type          = each.value
  key_name               = aws_key_pair.my_key.key_name
  vpc_security_group_ids = [aws_security_group.ec2_sg.id]
  user_data              = file("webscript.sh")

  tags = {
    Name        = "${each.key}-${local.env}"
    Environment = local.env
  }
}
```

The security group (name `terraform-ec2-sg-<env>`, ports 22/80/443) and the AMI data source are as in earlier modules; see the lab file.

### Step 4 – tfvars per environment

```hcl
# environments/dev.tfvars
instances = {
  "dev-micro-1" = "t3.micro"
}
environment = "dev"
```

```hcl
# environments/stage.tfvars
instances = {
  "stage-small-1" = "t3.small"
}
environment = "stage"
```

```hcl
# environments/prod.tfvars
instances = {
  "prod-small-1"  = "t3.small"
  "prod-medium-2" = "t3.medium"
}
environment = "prod"
```

> `t3.medium` is not Free Tier. Destroy prod right after the demo, or use smaller types.

### Step 5 – Init and create workspaces

```bash
terraform init                # Successfully configured the backend "s3"!
terraform workspace new dev
terraform workspace new stage
terraform workspace new prod
terraform workspace list
```

```
  default
  dev
  stage
* prod
```

`new` creates **and selects** the workspace; `*` marks the current one.

### Step 6 – Deploy each environment

Always: **select the workspace first, then pass the same environment's tfvars.**

```bash
terraform workspace select dev
terraform apply -var-file="environments/dev.tfvars"      # dev-micro-1-dev

terraform workspace select stage
terraform apply -var-file="environments/stage.tfvars"    # stage-small-1-stage

terraform workspace select prod
terraform apply -var-file="environments/prod.tfvars"     # prod-small-1-prod, prod-medium-2-prod
```

**Safety check demo** – still in `prod`:

```bash
terraform plan -var-file="environments/dev.tfvars"
```

```
Error: Resource precondition failed
Workspace and tfvars do not match! ...
```

### Step 7 – Verify

```bash
aws s3 ls s3://tf-state-ws-yourname-2026/ --recursive
```

```
env:/dev/global/terraform.tfstate
env:/prod/global/terraform.tfstate
env:/stage/global/terraform.tfstate
```

In the Console, every instance has an `Environment` tag.

### Step 8 – Cleanup

```bash
terraform workspace select dev   && terraform destroy -var-file="environments/dev.tfvars"
terraform workspace select stage && terraform destroy -var-file="environments/stage.tfvars"
terraform workspace select prod  && terraform destroy -var-file="environments/prod.tfvars"
cd backend-infra && terraform destroy
```

---

## ⚠️ The precondition does not protect `destroy`

`terraform destroy` works from the **state of the selected workspace**, not from the tfvars, and resource preconditions are **not evaluated** for resources being destroyed. So in the `prod` workspace:

```bash
terraform destroy -var-file="environments/dev.tfvars"   # destroys PROD!
```

The `-var-file` only satisfies the required variables. Everything in the prod state is deleted.

**Protection: the `tf.sh` wrapper** (in the lab folder). It always selects the workspace and the tfvars of the **same** environment, and asks for confirmation before destroying prod:

```bash
chmod +x tf.sh
./tf.sh dev plan
./tf.sh prod apply
./tf.sh prod destroy     # asks you to type "prod"
```

In companies this job is done by CI/CD pipelines: production applies and destroys need a manual approval and separate permissions.

| Guard | Stops a wrong apply | Stops a wrong destroy |
|---|---|---|
| `precondition` | ✅ | ❌ |
| `lifecycle { prevent_destroy = true }` | – | ✅ but in **every** workspace (value must be a literal) |
| `tf.sh` wrapper / pipeline | ✅ | ✅ |

---

## Workspace commands

| Command | Purpose |
|---|---|
| `terraform workspace list` | All workspaces, `*` = current |
| `terraform workspace new dev` | Create and select |
| `terraform workspace select dev` | Switch |
| `terraform workspace show` | Current workspace name |
| `terraform workspace delete dev` | Delete (destroy its resources first) |
| `terraform.workspace` | Current workspace name inside the code |

---

## Common errors

| Error | Cause | Fix |
|---|---|---|
| `S3 bucket "..." does not exist` | Backend bucket not created or name mismatch | Apply `backend-infra`; make both names identical; `terraform init` |
| `No valid credential sources found` | AWS CLI not configured or key expired | `aws sts get-caller-identity`; `aws configure` |
| `Package 'apache2' has no installation candidate` | Script and OS do not match | Ubuntu → `apt-get`, Amazon Linux 2023 → `dnf` |
| `no file exists at "mykey.pub"` | Key generated with another name (`my_key`) | Use `mykey` everywhere |
| `Backend initialization required` | Backend block changed | `terraform init -migrate-state` or `-reconfigure` |
| `Resource precondition failed – Workspace and tfvars do not match` | Wrong workspace for the tfvars | `terraform workspace show`, then select the right one |
| Terraform asks `var.environment – Enter a value:` | Forgot `-var-file` | Ctrl+C and pass the tfvars |
| `InvalidKeyPair.Duplicate` | Names without `${local.env}` in several workspaces | Keep the environment suffix in every name |

---

## Practice questions

1. Where is the state of the `stage` workspace stored with the S3 backend in this lab?
2. Why do `instances` and `environment` have no default value?
3. What does `local.env = terraform.workspace` give you that a variable would not?
4. You are in `prod` and run `terraform plan -var-file=environments/dev.tfvars`. What happens and why?
5. You are in `prod` and run `terraform destroy -var-file=environments/dev.tfvars`. What happens and why?
6. Why is `prevent_destroy` not a good fit for "protect only prod" in a workspace setup?
7. Give two limitations of workspaces for separating production from development.
8. Why must every resource name include the environment in this design?
