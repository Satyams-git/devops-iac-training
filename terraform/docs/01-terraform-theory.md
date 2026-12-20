# Module 01 – Terraform Theory

## 1. What is Terraform?

Terraform is an **Infrastructure as Code (IaC)** tool made by HashiCorp (first release 2014; HashiCorp became part of IBM in 2025). You describe the infrastructure you want — servers, networks, databases, DNS records — in `.tf` files, and Terraform creates, updates and deletes it for you.

> **Key idea:** write the code once, then build the same environment again and again, exactly the same way.

Terraform talks to each platform through a **provider**: AWS, Azure, Google Cloud, Kubernetes, GitHub, Cloudflare and thousands more are available on the [Terraform Registry](https://registry.terraform.io).

---

## 2. How infrastructure was built before IaC

Getting a server used to be a slow chain of teams and tickets:

1. The business team writes a requirement.
2. A business analyst documents it and starts approvals.
3. An architect designs the hardware and network.
4. Procurement buys hardware or raises a VM ticket.
5. Infra teams (system, storage, network, backup admins) each do their part by hand: create the VM, install the OS, attach storage, configure the network.

**Problems with this process**

| Problem | What it meant |
|---|---|
| Slow | Weeks of approvals and manual steps |
| Expensive | Dedicated hardware and a lot of people's time |
| Human error | Manual clicks and typing lead to mistakes |
| Inconsistent | Dev, test and prod never matched exactly |
| Wasteful | Over-sized or forgotten VMs kept costing money |

## 3. What changed with DevOps and Terraform

- **Provisioning** is done by `terraform apply` instead of tickets.
- **Approvals** happen in Git: a pull request with the code and the `terraform plan` output is reviewed before anything changes.
- **Admins become "infra coders"** who write and review code instead of clicking consoles.
- **Storage, backups and networking** are defined in code too, so they are repeatable.
- **Application teams** get environments from a CI/CD pipeline in minutes, without waiting for another team.

---

## 4. Infrastructure as Code: why it matters

| Benefit | Explanation |
|---|---|
| Consistency | The same code always builds the same environment |
| Speed | Minutes instead of days |
| Collaboration | Everyone works on the same code in Git |
| Audit trail | Every change is a commit: who, what, when, why |
| Safe changes | `terraform plan` shows what will be created, changed or destroyed **before** it happens |

### The Terraform workflow

```mermaid
flowchart LR
    A[Write .tf code] --> B[terraform init<br/>download providers]
    B --> C[terraform plan<br/>preview changes]
    C --> D[terraform apply<br/>create / update]
    D --> E[(terraform.tfstate<br/>what Terraform built)]
    E --> C
    D --> F[terraform destroy<br/>clean up]
```

- **init** downloads the providers and modules the code needs.
- **plan** compares your code with the state file and the real cloud, and shows the difference.
- **apply** makes the real changes and records them in the **state file**.
- **destroy** deletes everything that this code created.

---

## 5. Terraform in 2026: what is current

- **Licence:** in 2023 HashiCorp moved Terraform to the Business Source License (BSL). The community created **OpenTofu**, an open-source fork under the Linux Foundation. The language is almost the same, so what you learn here also works in OpenTofu.
- **IBM:** HashiCorp is now part of IBM. HCP Terraform (formerly Terraform Cloud) is IBM's hosted service.
- **S3 native state locking:** from Terraform 1.10 the S3 backend locks the state file itself (`use_lockfile = true`). A DynamoDB table is no longer needed (Module 08).
- **Import blocks:** from Terraform 1.5, an `import {}` block brings existing resources under Terraform's control through the normal plan/apply flow (Module 07).
- **Policy as code:** tools such as Sentinel and OPA check plans for security and compliance rules.
- **CI/CD and GitOps:** running Terraform from GitHub Actions, GitLab CI or Jenkins is standard practice (Module 16).

---

## 6. Terraform compared with other tools

### Terraform vs Ansible

Terraform is built for **provisioning**: it creates the infrastructure. Ansible is built for **configuration management**: it installs and configures software on servers that already exist.

- Terraform: "I want 3 EC2 instances in this VPC."
- Ansible: "On those 3 instances, install nginx and deploy this config file."

| Feature | Terraform | Ansible |
|---|---|---|
| Main use | Create and manage infrastructure | Configure servers and deploy software |
| Style | Declarative: you describe the end state | Tasks run in order, but most modules check the desired state |
| State | Keeps a state file (`terraform.tfstate`) | No state file; checks the live server each run |
| Idempotency | Built in (state + plan) | Most modules are idempotent; `shell`/`command` tasks need care |
| Language | HCL | YAML playbooks |
| Best for | Cloud resources: VPC, EC2, EKS, IAM, S3 | Packages, users, services, app deployment |

**In real projects you use both:** Terraform builds the servers, Ansible configures them. The capstone project in this repository does exactly that.

### Terraform vs AWS CloudFormation

| Feature | Terraform | AWS CloudFormation |
|---|---|---|
| Clouds | Multi-cloud (AWS, Azure, GCP, ...) | AWS only |
| Syntax | HCL (short and readable) | JSON or YAML (verbose in big projects) |
| State | Your state file (local or remote) | Managed by AWS |
| Reuse | Modules and the public Registry | Nested stacks, modules |
| Change preview | `terraform plan` | Change sets |

**Summary:** Terraform is flexible and portable across clouds; CloudFormation is deeply integrated with AWS but only works there.

---

## 7. Key terms

| Term | Meaning |
|---|---|
| Provider | Plugin that talks to one platform's API (for example `hashicorp/aws`) |
| Resource | One piece of infrastructure Terraform manages (`aws_instance`, `aws_s3_bucket`) |
| Data source | Reads existing information without creating anything (`data "aws_ami"`) |
| Variable | An input value, so the code is not hard-coded |
| Output | A value Terraform prints after apply (IP address, URL) |
| State | The file where Terraform records what it built |
| Module | A reusable folder of Terraform code |
| Backend | Where the state file is stored (local disk, S3, HCP Terraform) |

---

## Practice questions

1. What problems of the traditional "ticket-based" infrastructure process does IaC solve?
2. What does `terraform plan` compare before showing you a result?
3. What is the difference between a **resource** and a **data source**?
4. Give one task you would do with Terraform and one you would do with Ansible for the same web server.
5. Why do teams use OpenTofu, and is the language different from Terraform?
6. Name two advantages Terraform has over CloudFormation, and one advantage CloudFormation has.
7. What is stored in the state file, and why is it important?
