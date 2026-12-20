# Lab 11-expressions-functions – Expressions, functions, dynamic blocks, templatefile

Step-by-step guide: [`docs/11-expressions-functions.md`](../../docs/11-expressions-functions.md)

## Files

- `locals.tf`
- `main.tf`
- `outputs.tf`
- `render.tf`
- `sg.tf`
- `templates/index.html.tftpl`
- `templates/userdata.sh.tftpl`
- `variables.tf`

## Before you run

Terraform 1.10+ and AWS CLI configured. Creates one security group (free) and two local files in `rendered/`.

## Run

```bash
terraform init
terraform plan
terraform apply
terraform output
cat rendered/user-data.sh rendered/index.html
terraform console        # try: local.team, cidrsubnet("10.0.0.0/16", 8, 1)
terraform plan -var="environment=prod"
```

## Expected result

`name_prefix = "shop-app-dev"`, a security group with 3 rules from one `dynamic` block, and rendered files.

## Cleanup

```bash
terraform destroy
```
