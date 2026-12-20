# Lab 15-security – Secrets, sensitive values and code scanning

Step-by-step guide: [`docs/15-security.md`](../../docs/15-security.md)

## Files

- `.tflint.hcl`
- `main.tf`
- `outputs.tf`
- `scan-demo/main.tf`
- `secrets.tf`
- `variables.tf`

## Before you run

**Terraform 1.11+** and AWS CLI configured. Creates 2 Secrets Manager secrets (charged per day – destroy the same day) and 1 SSM parameter. For scanning install `tflint` and `checkov` (`pip install checkov`). Never apply `scan-demo/`.

## Run

```bash
export TF_VAR_api_key='demo-key-123'
terraform init
terraform apply
terraform output api_key_from_ssm
terraform state pull | grep secret_string_wo   # only the version number, no password
terraform apply -var='secret_version=2'          # rotate
cd scan-demo && terraform init -backend=false && tflint --init && tflint && checkov -d . --compact
```

## Expected result

Sensitive values are masked in the plan; the classic password is visible in the state, the write-only one is not; scanners report several findings for `scan-demo/`.

## Cleanup

```bash
terraform destroy
unset TF_VAR_api_key
```
