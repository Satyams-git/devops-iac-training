# Lab 12-modules – Writing your own module

Step-by-step guide: [`docs/12-modules.md`](../../docs/12-modules.md)

## Files

- `main.tf`
- `modules/web-server/README.md`
- `modules/web-server/main.tf`
- `modules/web-server/outputs.tf`
- `modules/web-server/templates/user_data.sh.tftpl`
- `modules/web-server/variables.tf`
- `modules/web-server/versions.tf`
- `outputs.tf`
- `variables.tf`

## Before you run

Terraform 1.10+ and AWS CLI configured. Creates 3 × t3.micro + 3 security groups in the default VPC – destroy right after the lab.

## Run

```bash
terraform init
terraform plan     # Plan: 6 to add
terraform apply
terraform output
terraform state list
```

## Expected result

`blog_url` and `shop_urls` (web1, web2). Each page shows its own name and message after 2–3 minutes.

## Cleanup

```bash
terraform destroy
```
