# Module 03 – AWS: S3, EC2, Security Group and SSH

**Goal:** create real AWS resources with Terraform: an S3 bucket, an EC2 instance, an SSH key pair and a security group, then log in to the server.

**Lab code:** [`labs/03-ec2-s3-ssh`](../labs/03-ec2-s3-ssh)

```mermaid
flowchart LR
    You[Your laptop<br/>mykey private key] -- "SSH port 22" --> SG
    subgraph AWS["AWS ap-south-1"]
      SG[Security group<br/>22, 80, 443 in] --> EC2[EC2 t3.micro<br/>Ubuntu 24.04]
      KP[Key pair<br/>mykey.pub] -.-> EC2
      S3[(S3 bucket)]
    end
```

---

## Prerequisites

- AWS CLI configured (`aws sts get-caller-identity` works) – see [Module 00](00-installation.md)
- Your IAM user can manage S3 and EC2 (AmazonS3FullAccess + AmazonEC2FullAccess, or AdministratorAccess for training)
- If your user has a permission boundary that only allows S3, EC2 creation will fail

> **Cost:** `t3.micro` is Free Tier eligible for accounts created after 15 July 2025 (older accounts: `t2.micro` and `t3.micro`). Always run `terraform destroy` at the end of the lab.

---

## Part A – S3 bucket and EC2 instance

### Step 1 – Working folder

```bash
mkdir terraform-aws && cd terraform-aws
```

### Step 2 – `main.tf`: Terraform settings and AWS provider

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

- `required_version` stops older Terraform versions from running this code.
- `version = "~> 6.0"` means "any 6.x release, but never 7.0". Major versions can contain breaking changes, so you pin the major version. This course uses `~> 6.0` in every lab.
- The provider reads your credentials from `aws configure` automatically.

```bash
terraform init
```

Expected: `Terraform has been successfully initialized!` and a new `.terraform.lock.hcl` file that records the exact provider version.

### Step 3 – `s3.tf`: an S3 bucket

```hcl
resource "aws_s3_bucket" "my_bucket" {
  bucket = "terraform-learning-yourname-2026" # CHANGE "yourname": S3 bucket names are globally unique

  tags = {
    Name        = "Terraform S3 Bucket"
    Environment = "Dev"
  }
}
```

S3 bucket names are unique **across all AWS accounts in the world**. If two people use the same name, the second gets `BucketAlreadyExists`. Put your own name in it.

```bash
terraform plan
terraform apply   # type "yes"
```

Check: AWS Console → S3 → Buckets.

> `terraform apply -auto-approve` skips the confirmation. Fine for a lab; in real projects always read the plan first.

### Step 4 – `ec2.tf`: an EC2 instance with the latest Ubuntu AMI

An **AMI** (Amazon Machine Image) decides which operating system the server runs. AMI IDs are different in every region and new ones are published every few weeks, so a hard-coded ID goes out of date. A **data source** finds the latest one for you.

```hcl
data "aws_ami" "ubuntu" {
  most_recent = true
  owners      = ["099720109477"] # Canonical, the publisher of Ubuntu

  filter {
    name   = "name"
    values = ["ubuntu/images/hvm-ssd-gp3/ubuntu-noble-24.04-amd64-server-*"]
  }

  filter {
    name   = "virtualization-type"
    values = ["hvm"]
  }
}

resource "aws_instance" "my_ec2" {
  ami           = data.aws_ami.ubuntu.id
  instance_type = "t3.micro"

  tags = {
    Name = "Terraform-EC2"
  }
}
```

| Line | Meaning |
|---|---|
| `data "aws_ami"` | Reads information from AWS; creates nothing |
| `most_recent = true` | If several AMIs match, take the newest |
| `owners = ["099720109477"]` | Only official Canonical images – anyone can publish an AMI called "ubuntu", so always fix the owner |
| `ubuntu-noble-24.04-amd64-server-*` | Ubuntu 24.04 LTS ("Noble"), Intel/AMD, server edition; `*` matches the release date |
| `instance_type = "t3.micro"` | 2 vCPU, 1 GB RAM |

```bash
terraform plan
terraform apply
```

Check: EC2 → Instances → `Terraform-EC2`, type `t3.micro`, state `running`.

> `terraform apply -target=aws_instance.my_ec2` applies only one resource. Use it only for troubleshooting; Terraform itself warns against routine use.

---

## Part B – Security group and SSH access

### Step 5 – Generate an SSH key pair

AWS Linux servers use SSH keys, not passwords. In the lab folder:

```bash
ssh-keygen -t ed25519 -f mykey -N ""
```

- `-t ed25519` – modern, short and secure key type (`-t rsa -b 4096` also works)
- `-f mykey` – creates `mykey` (private key, **never share it**) and `mykey.pub` (public key, goes to AWS)
- `-N ""` – no passphrase (lab only)

> Never put the private key in Git, chat or a shared folder. The repository `.gitignore` already excludes `mykey`.

### Step 6 – Replace `ec2.tf`: key pair + security group + instance + outputs

```hcl
data "aws_ami" "ubuntu" {
  most_recent = true
  owners      = ["099720109477"]

  filter {
    name   = "name"
    values = ["ubuntu/images/hvm-ssd-gp3/ubuntu-noble-24.04-amd64-server-*"]
  }

  filter {
    name   = "virtualization-type"
    values = ["hvm"]
  }
}

resource "aws_key_pair" "my_key" {
  key_name   = "terraform-key"
  public_key = file("mykey.pub")
}

resource "aws_security_group" "ec2_sg" {
  name        = "terraform-ec2-sg"
  description = "Allow SSH, HTTP and HTTPS traffic"

  ingress {
    description = "Allow SSH access"
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"] # Lab only. In real projects use your own IP/32.
  }

  ingress {
    description = "Allow HTTP access"
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  ingress {
    description = "Allow HTTPS access"
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  egress {
    description = "Allow all outbound traffic"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name = "Terraform-EC2-SG"
  }
}

resource "aws_instance" "my_ec2" {
  ami                    = data.aws_ami.ubuntu.id
  instance_type          = "t3.micro"
  key_name               = aws_key_pair.my_key.key_name
  vpc_security_group_ids = [aws_security_group.ec2_sg.id]

  tags = {
    Name = "Terraform-EC2"
  }
}

output "ec2_public_ip" {
  description = "Public IP of the EC2 instance"
  value       = aws_instance.my_ec2.public_ip
}

output "ec2_public_dns" {
  description = "Public DNS of the EC2 instance"
  value       = aws_instance.my_ec2.public_dns
}
```

**How it works**

- **Key pair:** `file("mykey.pub")` reads your public key; `aws_key_pair` uploads it to AWS as `terraform-key`.
- **Security group** is a virtual firewall:
  - Ingress 22 = SSH, 80 = HTTP, 443 = HTTPS.
  - `0.0.0.0/0` means "every IP address in the world". Acceptable for a short lab; in real projects allow SSH only from your own IP, for example `["49.36.10.25/32"]` (find it with `curl ifconfig.me`).
  - Egress allows all outbound traffic so the server can download packages. `protocol = "-1"` means all protocols.
- **Instance:** `key_name = aws_key_pair.my_key.key_name` creates an **implicit dependency** – Terraform knows to create the key pair first. `vpc_security_group_ids` attaches the firewall.
- **Outputs** print the public IP and DNS after apply.

### Step 7 – Apply

```bash
terraform validate
terraform plan
terraform apply
```

Expected:

```
Apply complete! Resources: 3 added, 0 changed, 1 destroyed.
```

Why "1 destroyed"? The Part A instance had no key pair. Adding a key pair to an existing instance forces a **replacement**. The S3 bucket is unchanged.

### Step 8 – Verify and connect

Console → EC2 → Instances: name `Terraform-EC2`, security group `terraform-ec2-sg` with ports 22/80/443, key pair `terraform-key`, state `running`.

```bash
terraform output ec2_public_ip
```

**Linux / macOS / Git Bash**

```bash
chmod 400 mykey
ssh -i mykey ubuntu@<public-ip>
```

**Windows PowerShell**

```powershell
icacls mykey /inheritance:r
icacls mykey /grant:r "$($env:USERNAME):(R)"
ssh -i mykey ubuntu@<public-ip>
```

- Restricting the key permissions is required; otherwise SSH refuses with `UNPROTECTED PRIVATE KEY FILE`.
- The default user is `ubuntu` on Ubuntu AMIs (`ec2-user` on Amazon Linux).

Inside the server:

```bash
hostname
lsb_release -a
exit
```

---

## Cleanup

```bash
terraform destroy   # type "yes"
```

Terraform deletes the instance, security group, key pair and bucket, using the state file to know what it created.

> If you uploaded files to the bucket, destroy fails with `BucketNotEmpty`. Empty it first: `aws s3 rm s3://<bucket-name> --recursive`.

---

## Files in this lab

| File | Purpose |
|---|---|
| `main.tf` | Terraform version, AWS provider, region |
| `s3.tf` | S3 bucket |
| `ec2.tf` | AMI data source, key pair, security group, instance, outputs |
| `mykey`, `mykey.pub` | Your SSH private and public key (you generate them; never commit) |

## Command recap

| Command | Purpose |
|---|---|
| `ssh-keygen -t ed25519 -f mykey -N ""` | Create the SSH key pair |
| `terraform init` | Download providers |
| `terraform validate` | Check syntax |
| `terraform plan` | Preview changes |
| `terraform apply` | Create or change resources |
| `terraform output` | Show outputs again |
| `ssh -i mykey ubuntu@<ip>` | Log in to the server |
| `terraform destroy` | Delete everything this code created |

---

## Common errors

| Error | Cause | Fix |
|---|---|---|
| `BucketAlreadyExists` | Someone already uses that bucket name | Change `yourname` in the bucket name |
| `UnauthorizedOperation` on EC2 | IAM user lacks EC2 permission or has an S3-only boundary | Fix the user's permissions |
| `no file exists at "mykey.pub"` | Key not generated, or generated in another folder | Run `ssh-keygen` inside the lab folder |
| `UNPROTECTED PRIVATE KEY FILE` | Key permissions too open | `chmod 400 mykey` or the `icacls` commands |
| `Permission denied (publickey)` | Wrong user name or wrong key | Use `ubuntu@` and `-i mykey` |
| `Connection timed out` on SSH | Port 22 not open, or wrong IP | Check the security group and `terraform output` |
| `BucketNotEmpty` on destroy | Bucket still has objects | `aws s3 rm s3://<bucket> --recursive` |

---

## Practice questions

1. Why is the AMI read with a data source instead of being hard-coded?
2. Why does the AMI data source filter on `owners`?
3. What does `~> 6.0` allow and what does it block?
4. Which line creates the dependency between the key pair and the instance? Is it implicit or explicit?
5. What does `0.0.0.0/0` mean in a security group rule, and how should SSH be restricted in production?
6. Why did adding a key pair replace the instance instead of updating it?
7. Which file should never leave your machine, and why?
8. What happens if you delete `terraform.tfstate` and then run `terraform destroy`?
