# Lab 14-data-sources-remote-state – Data sources, terraform_remote_state, provider alias

Step-by-step guide: [`docs/14-data-sources-remote-state.md`](../../docs/14-data-sources-remote-state.md)

## Files

- `app/app.tf`
- `app/data.tf`
- `app/main.tf`
- `app/outputs.tf`
- `network/main.tf`
- `network/outputs.tf`

## Before you run

Terraform 1.10+ and AWS CLI configured. `network/` creates a VPC (free); `app/` creates 1 × t3.micro and an S3 bucket in us-east-1.

## Run

```bash
cd network && terraform init && terraform apply && terraform output
cd ../app && terraform init && terraform apply && terraform output
```

## Expected result

`vpc_from_remote_state` and `vpc_from_data_source` show the same VPC ID; `backup_bucket_arn` is a bucket in us-east-1.

## Cleanup

```bash
cd app && terraform destroy
cd ../network && terraform destroy   # network last
```
