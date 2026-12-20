# Lab 06-count – count: several identical instances

Step-by-step guide: [`docs/06-count-for-each.md`](../../docs/06-count-for-each.md)

## Files

- `ec2-count.tf`
- `main.tf`
- `variables.tf`
- `webscript.sh`

## Before you run

- Terraform 1.10+ and AWS CLI configured (`aws sts get-caller-identity` works). Region: `ap-south-1`.
- Generate the SSH key in this folder: `ssh-keygen -t ed25519 -f mykey -N ""` (never commit `mykey`).

## Run

```bash
terraform init
terraform apply                          # 3 instances: Terraform-EC2-1..3
terraform apply -var="instance_count=2"   # removes the last one
```

## Expected result

`ec2_public_ip` is a list of 3 IPs; each web page shows a different host name.

## Cleanup

```bash
terraform destroy
```
