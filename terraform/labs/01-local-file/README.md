# Lab 01-local-file – Your first Terraform run (local file)

Step-by-step guide: [`docs/02-hcl-basics.md`](../../docs/02-hcl-basics.md)

## Files

- `main.tf`

## Before you run

- Terraform 1.10+ installed. No AWS account needed.

## Run

```bash
terraform init
terraform fmt
terraform validate
terraform plan
terraform apply
cat new.txt
```

## Expected result

`Apply complete! Resources: 1 added` and a file `new.txt` containing *We are now Learning Terraform IaC.*

## Cleanup

```bash
terraform destroy
```
