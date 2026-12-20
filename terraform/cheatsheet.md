# Terraform Cheat Sheet

## Core workflow

| Command | Purpose |
|---|---|
| `terraform init` | Download providers and modules, configure the backend |
| `terraform init -upgrade` | Allow newer provider/module versions than the lock file |
| `terraform init -migrate-state` | Copy existing state to a new/changed backend |
| `terraform init -reconfigure` | Reset backend settings, ignore the old state |
| `terraform fmt -recursive` | Format all `.tf` files |
| `terraform validate` | Check syntax and internal consistency |
| `terraform plan` | Preview changes |
| `terraform plan -out=plan.tfplan` | Save the reviewed plan |
| `terraform apply` | Apply (asks for `yes`) |
| `terraform apply plan.tfplan` | Apply exactly the saved plan (no prompt) |
| `terraform apply -auto-approve` | Skip the prompt (labs/CI only) |
| `terraform destroy` | Delete everything this configuration manages |
| `terraform output [name]` | Show outputs |
| `terraform show [plan.tfplan]` | Show the state, or a saved plan |
| `terraform console` | Try expressions and functions interactively |
| `terraform providers` | List the providers the configuration needs |
| `terraform version` | Terraform and provider versions |

## Variables

```bash
terraform plan -var="instance_type=t3.micro"
terraform plan -var-file="environments/dev.tfvars"
export TF_VAR_instance_type=t3.micro
```

Precedence (last wins): default → `TF_VAR_*` → `terraform.tfvars` → `*.auto.tfvars` → `-var` / `-var-file`.

## State

| Command / block | Purpose |
|---|---|
| `terraform state list` | Resources in the state |
| `terraform state show <addr>` | One resource in detail |
| `terraform plan -refresh-only` | Show drift (changes made outside Terraform) |
| `terraform apply -refresh-only` | Save real values into the state |
| `moved { from = ... to = ... }` | Rename an address without recreating |
| `removed { from = ... lifecycle { destroy = false } }` | Stop managing without deleting (1.7+) |
| `terraform state rm <addr>` | Stop managing (one-off, not reviewed in Git) |
| `import { to = ... id = ... }` | Adopt an existing resource (1.5+) |
| `terraform plan -generate-config-out=gen.tf` | Draft code for import blocks (experimental) |
| `terraform force-unlock <LOCK_ID>` | Remove a stale lock – only if nobody else is running |

## Workspaces

```bash
terraform workspace list
terraform workspace new dev
terraform workspace select dev
terraform workspace show
terraform workspace delete dev      # destroy its resources first
```

Inside code: `terraform.workspace`.

## Remote backend (S3, Terraform 1.10+)

```hcl
terraform {
  backend "s3" {
    bucket       = "tf-state-yourname-2026"
    key          = "project/terraform.tfstate"
    region       = "ap-south-1"
    use_lockfile = true
    encrypt      = true
  }
}
```

## References and expressions

```hcl
var.instance_type                                   # variable
local.env                                           # local value
aws_instance.web.public_ip                          # resource attribute
data.aws_ami.ubuntu.id                              # data source attribute
module.vpc.private_subnets                          # module output
aws_instance.web[0].id                              # count instance
aws_instance.web["web-1"].id                        # for_each instance
aws_instance.web[*].public_ip                       # splat (list)
{ for k, v in aws_instance.web : k => v.public_ip } # for expression (map)
"${var.name}-${local.env}"                          # string interpolation
var.enabled ? 1 : 0                                 # conditional
```

## Meta-arguments

| Meta-argument | Use |
|---|---|
| `count` | N identical copies, or on/off (`count = var.create ? 1 : 0`) |
| `for_each` | One copy per map key / set element |
| `depends_on` | Explicit dependency when Terraform cannot see one |
| `provider` | Use an aliased provider (another region/account) |
| `lifecycle` | `create_before_destroy`, `prevent_destroy`, `ignore_changes`, `replace_triggered_by`, `precondition`, `postcondition` |

## Debugging and logs

```bash
terraform apply -no-color plan.tfplan 2>&1 | tee apply.log   # keep a log
export TF_LOG=DEBUG TF_LOG_PATH=./tf-debug.log               # detailed debug log
unset TF_LOG TF_LOG_PATH
```

## AWS CLI helpers used in the labs

```bash
export AWS_PAGER=""
aws sts get-caller-identity
aws ec2 describe-instances --query "Reservations[].Instances[].[InstanceId,State.Name,Tags[?Key=='Name']|[0].Value]" --output table
aws s3 ls
aws s3api list-object-versions --bucket <bucket> --prefix <key>
aws eks update-kubeconfig --region ap-south-1 --name <cluster>
curl ifconfig.me                                              # your public IP for security groups
```

## Advanced (Modules 11–16)

```bash
terraform console                          # try functions: cidrsubnet("10.0.0.0/16", 8, 1)
terraform init -upgrade                    # after changing a module/provider version
terraform state list | grep module.        # resources inside modules
terraform state pull > state.json          # inspect state (contains secrets – delete after)
tflint --init && tflint --recursive        # lint
checkov -d . --compact                     # security scan
trivy config .                             # security scan (alternative)
terraform fmt -check -recursive            # what CI runs
terraform plan -detailed-exitcode          # exit 2 = changes (drift detection in CI)
```

| Block / argument | Module |
|---|---|
| `locals { }`, `dynamic "x" { }`, `templatefile()` | 11 |
| `module "x" { source = ... }` | 12 |
| `lifecycle { create_before_destroy, prevent_destroy, ignore_changes, replace_triggered_by }`, `moved`, `removed` | 13 |
| `data "terraform_remote_state"`, `provider { alias = ... }` | 14 |
| `sensitive = true`, `ephemeral "..."`, `*_wo` arguments | 15 |
| GitHub Actions + `aws-actions/configure-aws-credentials` (OIDC) | 16 |
