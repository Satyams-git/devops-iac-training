# Terraform Training

Learn Terraform from your first `terraform apply` to a production-style VPC + EKS cluster on AWS, reusable modules, secure secrets handling and a CI/CD pipeline. Every module has a step-by-step guide, working lab code, expected output, cleanup steps, common errors and practice questions.

## Before you start

1. Follow [Module 00 – Installation](docs/00-installation.md): Terraform **1.10+**, AWS CLI v2, kubectl.
2. Use a **training** AWS account. All labs use region **ap-south-1 (Mumbai)**.
3. Bucket names in the labs contain `yourname` – replace it with your own name (S3 bucket names are unique worldwide).
4. **Run `terraform destroy` at the end of every lab.** Several labs create resources that cost money.

## Modules

| # | Module | Lab code | AWS cost |
|---|---|---|---|
| 00 | [Installation: AWS CLI, Terraform, kubectl](docs/00-installation.md) | – | Free |
| 01 | [Terraform theory, IaC, Terraform vs Ansible/CloudFormation](docs/01-terraform-theory.md) | – | Free |
| 02 | [HCL basics and your first run](docs/02-hcl-basics.md) | [labs/01-local-file](labs/01-local-file) | Free (no AWS) |
| 03 | [S3, EC2, security group and SSH](docs/03-ec2-s3-ssh.md) | [labs/03-ec2-s3-ssh](labs/03-ec2-s3-ssh) | Free Tier |
| 04 | [Variables, tfvars and precedence](docs/04-variables.md) | [labs/04-variables](labs/04-variables) | Free Tier* |
| 05 | [user_data: self-configuring web server](docs/05-user-data.md) | [labs/05-user-data](labs/05-user-data) | Free Tier |
| 06 | [count and for_each](docs/06-count-for-each.md) | [labs/06-count](labs/06-count), [labs/06-for-each](labs/06-for-each) | Low |
| 07 | [State management and import](docs/07-state-and-import.md) | [labs/07-state-import](labs/07-state-import) | Free Tier |
| 08 | [Remote backend with S3 and native locking](docs/08-remote-backend-s3.md) | [labs/08-remote-backend](labs/08-remote-backend) | Low |
| 09 | [Workspaces and environments](docs/09-workspaces.md) | [labs/09-workspaces](labs/09-workspaces) | Low–medium |
| 10 | [AWS VPC and EKS with modules](docs/10-vpc-and-eks.md) | [labs/10-eks-vpc](labs/10-eks-vpc) | **Paid – clean up the same day** |

### Advanced

| # | Module | Lab code | AWS cost |
|---|---|---|---|
| 11 | [Expressions, functions, dynamic blocks, templatefile](docs/11-expressions-functions.md) | [labs/11-expressions-functions](labs/11-expressions-functions) | Free |
| 12 | [Writing your own modules](docs/12-modules.md) | [labs/12-modules](labs/12-modules) | Low (3 × t3.micro) |
| 13 | [lifecycle, depends_on, moved and removed](docs/13-lifecycle-refactoring.md) | [labs/13-lifecycle-refactoring](labs/13-lifecycle-refactoring) | Free |
| 14 | [Data sources, remote state, provider aliases](docs/14-data-sources-remote-state.md) | [labs/14-data-sources-remote-state](labs/14-data-sources-remote-state) | Free Tier |
| 15 | [Security: secrets, state, tflint, Checkov](docs/15-security.md) | [labs/15-security](labs/15-security) | Cents (Secrets Manager) |
| 16 | [CI/CD with GitHub Actions and OIDC](docs/16-cicd-github-actions.md) | [labs/16-cicd-github-actions](labs/16-cicd-github-actions) | Free |

\* `t3.small` and `t3.medium` are Free Tier only for some accounts; destroy right after the lab.

## Reference

- [Command cheat sheet](cheatsheet.md)
- [Troubleshooting: all common errors in one place](troubleshooting.md)

## How to use a lab

```bash
cd terraform/labs/03-ec2-s3-ssh
cat README.md                              # what this lab does
ssh-keygen -t ed25519 -f mykey -N ""       # only if the lab needs an SSH key
terraform init
terraform plan
terraform apply
# ... explore ...
terraform destroy
```

Each lab folder is an independent Terraform project with its own state. Never copy files from two labs into one folder.

## Conventions used in this course

- AWS provider pinned to `~> 6.0`, Terraform `>= 1.10.0`.
- Ubuntu 24.04 AMI found with a `data "aws_ami"` block – no hard-coded AMI IDs.
- Security groups attached with `vpc_security_group_ids`.
- SSH open to `0.0.0.0/0` **only in labs**; in real projects allow only your own IP (`x.x.x.x/32`).
- State is never committed to Git (see the repository `.gitignore`).
