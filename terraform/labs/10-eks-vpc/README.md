# Lab 10-eks-vpc – VPC + EKS with community modules

Step-by-step guide: [`docs/10-vpc-and-eks.md`](../../docs/10-vpc-and-eks.md)

## Files

- `backend-bootstrap/main.tf`
- `backend-bootstrap/terraform.tf`
- `eks-cluster/eks.tf`
- `eks-cluster/outputs.tf`
- `eks-cluster/provider.tf`
- `eks-cluster/terraform.tf`
- `eks-cluster/variables.tf`
- `eks-cluster/vpc.tf`

## Before you run

- Terraform 1.10+ and AWS CLI configured (`aws sts get-caller-identity` works). Region: `ap-south-1`.
- Replace `yourname` in `backend-bootstrap/main.tf` and `eks-cluster/terraform.tf` (same name in both). Check the Elastic IP quota first (see the module doc).

## Run

```bash
cd backend-bootstrap && terraform init && terraform apply
cd ../eks-cluster && terraform init
terraform plan -out=plan.tfplan
terraform apply plan.tfplan           # 15-20 minutes
aws eks update-kubeconfig --region ap-south-1 --name demo-eks-cluster
kubectl get nodes -o wide
```

## Expected result

2 nodes `Ready` (v1.36, Amazon Linux 2023) with private IPs only; system pods `Running`.

> 💰 EKS, NAT Gateway and t3.medium nodes are billed per hour. Clean up the same day.

## Cleanup

```bash
kubectl delete svc demo; kubectl delete deployment demo   # if you deployed the test app
cd eks-cluster && terraform destroy
cd ../backend-bootstrap && terraform destroy
```
