# Lab 07-state-import – Import an existing EC2 instance

Step-by-step guide: [`docs/07-state-and-import.md`](../../docs/07-state-and-import.md)

## Files

- `import.tf`
- `main.tf`

## Before you run

- Terraform 1.10+ and AWS CLI configured (`aws sts get-caller-identity` works). Region: `ap-south-1`.
- Create an instance named `Imported-EC2` in the Console, then put its **Instance ID** and **AMI ID** into `import.tf`. Use this folder empty of any other lab files.

## Run

```bash
terraform init
terraform plan     # Plan: 1 to import, 0 to add, 0 to change, 0 to destroy
terraform apply
terraform plan     # No changes.
```

## Expected result

`Apply complete! Resources: 1 imported` and a clean `terraform plan` afterwards. Never apply an import plan that says *must be replaced*.

## Cleanup

```bash
terraform destroy   # deletes the imported instance
```
