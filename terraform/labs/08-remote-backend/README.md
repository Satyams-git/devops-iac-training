# Lab 08-remote-backend – Remote backend with S3 and native locking

Step-by-step guide: [`docs/08-remote-backend-s3.md`](../../docs/08-remote-backend-s3.md)

## Files

- `backend-setup/dynamodb-legacy.tf.optional`
- `backend-setup/providers.tf`
- `backend-setup/s3.tf`
- `backend-setup/terraform.tf`
- `main-project/ec2.tf`
- `main-project/main.tf`
- `main-project/variable.tf`
- `main-project/webscript.sh`

## Before you run

- Terraform 1.10+ and AWS CLI configured (`aws sts get-caller-identity` works). Region: `ap-south-1`.
- Generate the SSH key in `main-project/`: `ssh-keygen -t ed25519 -f mykey -N ""` (never commit `mykey`).
- Replace `yourname` in `backend-setup/s3.tf` and in the commented backend block of `main-project/main.tf` (same name in both).

## Run

```bash
cd main-project && ssh-keygen -t ed25519 -f mykey -N "" && terraform init && terraform apply   # local state
cd ../backend-setup && terraform init && terraform apply                                      # the bucket
cd ../main-project   # uncomment the backend block in main.tf, then:
terraform init -migrate-state
terraform state list
```

## Expected result

State object at `s3://tf-state-yourname-2026/global/statefile/terraform.tfstate`; a second terminal running `terraform plan` during an apply gets *Error acquiring the state lock*.

## Cleanup

```bash
cd main-project && terraform destroy
cd ../backend-setup && terraform destroy
```
