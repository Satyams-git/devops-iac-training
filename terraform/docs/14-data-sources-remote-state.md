# Module 14 – Data Sources, terraform_remote_state and Provider Aliases

**Goal:** read information that Terraform does **not** manage (data sources), share outputs between **separate Terraform projects** (remote state), and deploy to **several regions or accounts** from one project (provider aliases).

**Lab code:** [`labs/14-data-sources-remote-state`](../labs/14-data-sources-remote-state) – two projects: `network/` (VPC, free) and `app/` (1 × t3.micro + 1 S3 bucket in us-east-1).

---

## 1. Data sources

A **resource** creates and manages something. A **data source** only **reads** something that already exists – created by the Console, another team, another Terraform project, or AWS itself.

```hcl
data "<TYPE>" "<NAME>" {
  # filters / arguments
}
# use: data.<TYPE>.<NAME>.<ATTRIBUTE>
```

You already used one: `data "aws_ami" "ubuntu"` finds the newest Ubuntu image.

| Data source | Returns | Typical use |
|---|---|---|
| `aws_ami` | Newest AMI matching filters | Never hard-code AMI IDs |
| `aws_availability_zones` | AZ names in the region | Spread subnets across AZs |
| `aws_caller_identity` | Account ID, user/role ARN | Unique names, IAM policies, safety checks |
| `aws_region` | Current region | Build ARNs/URLs |
| `aws_vpc` / `aws_subnets` | Existing network by ID or tags | Build into a VPC you did not create |
| `aws_iam_policy_document` | Policy JSON written in HCL | Clean IAM policies (Module 16) |
| `aws_secretsmanager_secret_version`, `aws_ssm_parameter` | Stored secrets/config | Module 15 |
| `aws_route53_zone`, `aws_acm_certificate` | Existing DNS zone / certificate | Attach to load balancers |

Data sources are read during **plan**. If the thing does not exist you get an error like `no matching VPC found` – a useful early check.

```hcl
data "aws_availability_zones" "available" {
  state = "available"
}

resource "aws_subnet" "public" {
  count             = 2
  availability_zone = data.aws_availability_zones.available.names[count.index]
  cidr_block        = cidrsubnet(aws_vpc.main.cidr_block, 8, count.index + 1)
  # ...
}
```

---

## 2. Splitting infrastructure into several projects

One big Terraform project for everything has problems: every plan is slow, one mistake can touch everything, and all teams need the same permissions. Companies split by **layer** and **owner**:

```mermaid
flowchart LR
    subgraph N["network project (network team)"]
      NS[(state:<br/>network/terraform.tfstate)]
      NO[outputs:<br/>vpc_id, public_subnet_ids]
    end
    subgraph A["app project (app team)"]
      RS["data terraform_remote_state"]
      APP[SG + EC2 in the shared VPC]
    end
    NO --> NS
    NS -- read-only --> RS --> APP
```

The app project needs the VPC ID and subnet IDs. Three ways to get them:

| Way | How | Pros / cons |
|---|---|---|
| Copy IDs into tfvars | `vpc_id = "vpc-0abc..."` | Simple, but breaks when the VPC is rebuilt |
| `terraform_remote_state` | Read the other project's **outputs** from its state | Exact, no lookup; but needs read access to the whole state file |
| Data source with tags | `data "aws_vpc" { tags = { Name = "shared-vpc" } }` | Loosely coupled, needs only AWS read permissions; depends on tagging discipline |

---

## 3. terraform_remote_state

```hcl
data "terraform_remote_state" "network" {
  backend = "s3"
  config = {
    bucket = "tf-state-yourname-2026"
    key    = "network/terraform.tfstate"
    region = "ap-south-1"
  }
}

locals {
  vpc_id     = data.terraform_remote_state.network.outputs.vpc_id
  subnet_ids = data.terraform_remote_state.network.outputs.public_subnet_ids
}
```

- Only **outputs** of the other project are visible – not its resources. The network team decides what to share.
- It is read-only; the app project can never change the network state.
- The reader needs permission to read the **entire** state file, which can contain secrets. Many teams therefore prefer data sources with tags, or publish values to SSM Parameter Store.
- The lab uses `backend = "local"` with `path = "../network/terraform.tfstate"` so you need no bucket; the S3 version is shown above and in the code.

---

## 4. Provider aliases – several regions or accounts

One `provider "aws"` block = one region + one set of credentials. For a second region add another block with an **alias**:

```hcl
provider "aws" {
  region = "ap-south-1"            # default provider
}

provider "aws" {
  alias  = "virginia"
  region = "us-east-1"
}

resource "aws_s3_bucket" "backup" {
  provider = aws.virginia          # this resource goes to us-east-1
  bucket   = "app-backup-${data.aws_caller_identity.current.account_id}-use1"
}
```

Real uses:

- **ACM certificates for CloudFront** must be in `us-east-1`.
- Disaster recovery / backup copies in a second region.
- **Another AWS account** (e.g. a shared DNS account):
  ```hcl
  provider "aws" {
    alias  = "dns"
    region = "ap-south-1"
    assume_role {
      role_arn = "arn:aws:iam::<DNS_ACCOUNT_ID>:role/terraform-dns"
    }
  }
  ```

Passing an aliased provider into a module:

```hcl
module "dr_bucket" {
  source    = "./modules/bucket"
  providers = {
    aws = aws.virginia
  }
}
```

> AWS provider 6 also lets many resources take a `region = "us-east-1"` argument directly, without a second provider block. Aliases are still needed for other accounts/credentials and for modules.

---

## 5. Hands-on lab

### Step 1 – The network project

```bash
cd terraform/labs/14-data-sources-remote-state/network
terraform init
terraform apply
terraform output
```

```
public_subnet_ids = ["subnet-0aa...", "subnet-0bb..."]
vpc_cidr = "10.20.0.0/16"
vpc_id = "vpc-0123..."
```

The state is now in `network/terraform.tfstate`.

### Step 2 – The app project reads it

```bash
cd ../app
terraform init
terraform plan
```

In the plan, check:

- `aws_security_group.app` → `vpc_id` is the network project's VPC
- `aws_instance.app` → `subnet_id` is `shared-public-1`
- `aws_s3_bucket.backup` is planned (its region comes from the aliased provider)

```bash
terraform apply
terraform output
```

```
account_id            = "123456789012"
ami_used              = "ubuntu/images/hvm-ssd-gp3/ubuntu-noble-24.04-amd64-server-2026..."
app_url               = "http://13.x.x.x"
region                = "ap-south-1"
vpc_from_data_source  = "vpc-0123..."
vpc_from_remote_state = "vpc-0123..."    # same VPC, found two different ways
backup_bucket_arn     = "arn:aws:s3:::app-backup-123456789012-use1"
```

Open `app_url` after 2–3 minutes. Check the bucket region:

```bash
aws s3api get-bucket-location --bucket app-backup-<ACCOUNT_ID>-use1
# "LocationConstraint": null   ← null means us-east-1
```

### Step 3 – Experiment

In `network/outputs.tf` remove the `vpc_id` output, `terraform apply` in `network/`, then `terraform plan` in `app/`:

```
Error: Unsupported attribute
This object does not have an attribute named "vpc_id".
```

The app depends on the network project's **outputs** – they are a contract between teams. Put the output back and apply again.

### Cleanup – reverse order

```bash
cd app && terraform destroy
cd ../network && terraform destroy
```

Destroying `network` first fails: the subnet is still used by the app instance (`DependencyViolation`).

---

## 6. Common errors

| Error | Cause | Fix |
|---|---|---|
| `Unable to find remote state` / `No stored state was found` | Wrong path/bucket/key, or the other project was never applied | Check config; apply the other project first |
| `This object does not have an attribute named "x"` | The other project has no such **output** | Add the output there and apply |
| `no matching EC2 VPC found` | Data source filter matches nothing (wrong tag/region) | Check tags and region |
| `multiple EC2 VPCs matched` | Filter too broad | Add more filters |
| `Provider configuration not present` | Resource with `provider = aws.x` but no alias `x` | Add the provider block |
| `BucketAlreadyExists` for the backup bucket | Name taken | Names include your account ID; add a suffix |
| `DependencyViolation` destroying network | App resources still inside the VPC | Destroy `app` first |

---

## Practice questions

1. What is the difference between a resource and a data source?
2. Why should AMI IDs be looked up with a data source?
3. Name three ways a project can get a VPC ID created by another project. Pros and cons?
4. What can `terraform_remote_state` read from another state – and what not?
5. Why can giving access to a remote state file be a security risk?
6. When are data sources evaluated, and why is that useful?
7. Why must CloudFront certificates be created with a us-east-1 provider?
8. How do you pass an aliased provider into a module?
9. How would you manage resources in a second AWS account from the same project?
10. In which order must the two lab projects be destroyed, and why?
