# Lab 05-user-data – user_data: Apache web server on first boot

Step-by-step guide: [`docs/05-user-data.md`](../../docs/05-user-data.md)

## Files

- `ec2.tf`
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
terraform output website_url
```

## Expected result

After 2–3 minutes, `http://<public-ip>` shows *We are learning Terraform* and the server's host name.

## Cleanup

```bash
terraform destroy
```
