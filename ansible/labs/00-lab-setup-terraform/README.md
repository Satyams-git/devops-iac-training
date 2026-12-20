# Lab 00-lab-setup-terraform – Optional: build the Ansible lab with Terraform

Step-by-step guide: [`docs/00-lab-setup.md`](../../docs/00-lab-setup.md)

## Files

- `.gitignore`
- `inventory.tftpl`
- `main.tf`
- `outputs.tf`
- `terraform.tfvars.example`
- `variables.tf`

## Before you run

Terraform 1.10+, AWS CLI configured, and the SSH key from Module 00 Step 1 (`ansible-key`, `ansible-key.pub`).

## Run

```bash
cp terraform.tfvars.example terraform.tfvars   # set public_key_path
terraform init
terraform apply
terraform output
cat inventory.generated.ini
```

## Expected result

3 instances (Ansible-Master, Ansible-Worker1, Ansible-Worker2), security group `ansible-sg`, key pair `ansible-key`, and `inventory.generated.ini` with the workers' private IPs.

## Cleanup

```bash
terraform destroy
```
