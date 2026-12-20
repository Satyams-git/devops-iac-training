# DevOps IaC Training – Terraform & Ansible

Hands-on training material for **Infrastructure as Code** on AWS:

- **Terraform** – provision infrastructure (networks, servers, buckets, Kubernetes clusters)
- **Ansible** – configure servers and deploy applications
- **Capstone project** – Terraform builds the AWS infrastructure, Ansible configures it and deploys a small Python web app behind a load balancer

Every module has a step-by-step guide, working lab code, expected output, cleanup steps, common errors and practice questions.

```mermaid
flowchart LR
    A[Terraform<br/>Modules 00–16] --> C[Capstone<br/>Terraform + Ansible]
    B[Ansible<br/>Modules 00–05] --> C
    C --> D((Production-style<br/>web app on AWS))
```

## Repository layout

```
devops-iac-training/
├── terraform/
│   ├── README.md          # Terraform course map
│   ├── docs/              # one guide per module
│   ├── labs/              # runnable code, one folder per lab
│   ├── cheatsheet.md
│   └── troubleshooting.md
├── ansible/
│   ├── README.md          # Ansible course map
│   ├── docs/              # one guide per module
│   ├── labs/              # one Ansible project per lab
│   ├── cheatsheet.md
│   └── troubleshooting.md
└── capstone/
    ├── README.md          # step-by-step project guide
    ├── app/               # Flask app (gunicorn)
    ├── terraform/         # VPC, 2 web servers, ALB + inventory handoff
    └── ansible/           # roles common/nginx/app, vault, rolling update
```

## Learning path

| Track | Start here |
|---|---|
| Terraform | [terraform/README.md](terraform/README.md) |
| Ansible | [ansible/README.md](ansible/README.md) |
| Capstone project | [capstone/README.md](capstone/README.md) |

Suggested order: Terraform 00–10 → Ansible 00–05 → Terraform advanced (11–16) → Capstone.

## Prerequisites

- An AWS account for practice (do **not** use a production account)
- A Linux shell: Ubuntu/WSL on Windows, macOS, or an Ubuntu EC2 workstation
- Basic Linux commands and SSH
- Tools are installed step by step in [Terraform Module 00](terraform/docs/00-installation.md)

## Golden rules

1. **Clean up after every lab** (`terraform destroy`). Some labs create paid resources.
2. **Never commit secrets:** state files, SSH private keys, AWS access keys, Ansible vault passwords or unencrypted vault files. The `.gitignore` blocks the common ones – still check `git status` before every commit.
3. Replace `yourname` in bucket names with your own name. S3 bucket names are unique worldwide.
4. SSH open to `0.0.0.0/0` is for labs only. In real projects allow only your own IP.
5. Read the error message first – then check the module's error table and the troubleshooting pages ([Terraform](terraform/troubleshooting.md), [Ansible](ansible/troubleshooting.md)).

## Versions used

| Tool | Version |
|---|---|
| Terraform | 1.10 or newer |
| AWS provider | `~> 6.0` |
| AWS CLI | v2 |
| Kubernetes (EKS lab) | 1.36 |
| Ansible | `ansible` package from the official PPA (ansible-core 2.2x) |
| OS for lab servers | Ubuntu 24.04 LTS |
| Region | `ap-south-1` (Mumbai) |
