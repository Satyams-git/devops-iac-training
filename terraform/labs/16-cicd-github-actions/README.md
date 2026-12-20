# Lab 16-cicd-github-actions – CI/CD with GitHub Actions and OIDC

Step-by-step guide: [`docs/16-cicd-github-actions.md`](../../docs/16-cicd-github-actions.md)

## Files

- `infra/.tflint.hcl`
- `infra/backend.tf`
- `infra/main.tf`
- `oidc-bootstrap/main.tf`
- `oidc-bootstrap/outputs.tf`
- `oidc-bootstrap/terraform.tfvars.example`
- `oidc-bootstrap/variables.tf`
- `workflow/terraform.yml`

## Before you run

Your own copy of this repository on GitHub, Terraform 1.10+ and AWS CLI configured (admin, for the bootstrap only).

## Run

```bash
cd oidc-bootstrap
cp terraform.tfvars.example terraform.tfvars   # fill in owner, repo, your_name
terraform init && terraform apply && terraform output
# GitHub: secret AWS_ROLE_ARN + environment "production" with required reviewers
# infra/backend.tf: bucket = state_bucket output
# copy workflow/terraform.yml to .github/workflows/ in the repo root, commit, push
```

## Expected result

Pull requests show a Terraform plan in the job summary; merges to main apply after approval. No AWS access keys are stored in GitHub.

## Cleanup

```bash
cd infra && terraform init && terraform destroy
cd ../oidc-bootstrap && terraform destroy
# remove .github/workflows/terraform.yml, the secret and the environment
```
