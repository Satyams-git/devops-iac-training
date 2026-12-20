# Lab 03-ec2-s3-ssh – S3 bucket, EC2, security group and SSH

Step-by-step guide: [`docs/03-ec2-s3-ssh.md`](../../docs/03-ec2-s3-ssh.md)

## Files

- `ec2.tf`
- `main.tf`
- `s3.tf`

## Before you run

- Terraform 1.10+ and AWS CLI configured (`aws sts get-caller-identity` works). Region: `ap-south-1`.
- Generate the SSH key in this folder: `ssh-keygen -t ed25519 -f mykey -N ""` (never commit `mykey`).
- In `s3.tf`, replace `yourname` in the bucket name.

## Run

```bash
terraform init
terraform plan
terraform apply
terraform output ec2_public_ip
chmod 400 mykey
ssh -i mykey ubuntu@<public-ip>
```

## Expected result

4 resources (bucket, key pair, security group, instance) and outputs `ec2_public_ip`, `ec2_public_dns`. SSH login as `ubuntu` works.

## Cleanup

```bash
terraform destroy
```
