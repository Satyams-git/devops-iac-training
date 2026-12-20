# Lab 06-for-each – for_each: named instances from a map

Step-by-step guide: [`docs/06-count-for-each.md`](../../docs/06-count-for-each.md)

## Files

- `ec2-foreach.tf`
- `main.tf`
- `variables.tf`
- `webscript.sh`

## Before you run

- Terraform 1.10+ and AWS CLI configured (`aws sts get-caller-identity` works). Region: `ap-south-1`.
- Generate the SSH key in this folder: `ssh-keygen -t ed25519 -f mykey -N ""` (never commit `mykey`).

## Run

```bash
terraform init
terraform apply
terraform output ec2_public_ips
```

## Expected result

A map `{ "Test-instance-1-micro" = "...", "Test-instance-2-small" = "..." }`. Removing one map entry destroys only that instance.

## Cleanup

```bash
terraform destroy
```
