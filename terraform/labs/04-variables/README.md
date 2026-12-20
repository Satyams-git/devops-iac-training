# Lab 04-variables – Variables, terraform.tfvars and precedence

Step-by-step guide: [`docs/04-variables.md`](../../docs/04-variables.md)

## Files

- `ec2.tf`
- `main.tf`
- `terraform.tfvars`
- `variables.tf`

## Before you run

- Terraform 1.10+ and AWS CLI configured (`aws sts get-caller-identity` works). Region: `ap-south-1`.
- Generate the SSH key in this folder: `ssh-keygen -t ed25519 -f mykey -N ""` (never commit `mykey`).

## Run

```bash
terraform init
terraform plan                                  # instance_type = t3.small (from terraform.tfvars)
terraform plan -var="instance_type=t3.micro"   # command line wins
terraform apply
```

## Expected result

The plan shows the values from `terraform.tfvars` (`t3.small`, `training-ec2-sg`) unless overridden with `-var`.

## Cleanup

```bash
terraform destroy
```
