# Lab 09-workspaces – Workspaces + tfvars + safety checks

Step-by-step guide: [`docs/09-workspaces.md`](../../docs/09-workspaces.md)

## Files

- `backend-infra/s3.tf`
- `backend-infra/terraform.tf`
- `ec2.tf`
- `environments/dev.tfvars`
- `environments/prod.tfvars`
- `environments/stage.tfvars`
- `main.tf`
- `tf.sh`
- `variables.tf`
- `webscript.sh`

## Before you run

- Terraform 1.10+ and AWS CLI configured (`aws sts get-caller-identity` works). Region: `ap-south-1`.
- Generate the SSH key in this folder: `ssh-keygen -t ed25519 -f mykey -N ""` (never commit `mykey`).
- Replace `yourname` in `backend-infra/s3.tf` and in the backend block of `main.tf` (same name in both).

## Run

```bash
cd backend-infra && terraform init && terraform apply && cd ..
ssh-keygen -t ed25519 -f mykey -N ""
terraform init
terraform workspace new dev && terraform workspace new stage && terraform workspace new prod
./tf.sh dev apply
./tf.sh stage apply
./tf.sh prod apply
```

## Expected result

Three state files under `env:/dev|stage|prod/global/terraform.tfstate`; resource names end with `-dev`, `-stage`, `-prod`. Passing the wrong tfvars to `plan`/`apply` fails the precondition.

> The precondition does **not** run on `destroy`. Always destroy through `tf.sh` (or select the workspace yourself and double-check with `terraform workspace show`).

## Cleanup

```bash
./tf.sh dev destroy
./tf.sh stage destroy
./tf.sh prod destroy
cd backend-infra && terraform destroy
```
