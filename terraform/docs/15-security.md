# Module 15 – Terraform Security: Secrets, State and Code Scanning

**Goal:** keep passwords and keys out of Git and out of state, protect the state file, and catch insecure configuration **before** `apply` with tflint, Checkov and Trivy.

**Lab code:** [`labs/15-security`](../labs/15-security) – 2 Secrets Manager secrets (about $0.40 per secret per month, charged per day – destroy the same day) and 1 SSM parameter (free). Needs **Terraform 1.11+**.

---

## 1. Where secrets leak in Terraform

```mermaid
flowchart LR
    S((Secret)) --> G[Git repo<br/>.tf / .tfvars]
    S --> P[Plan output / CI logs]
    S --> ST[(terraform.tfstate)]
    S --> PF[Saved plan file]
    G -.->|leak| X[Anyone with repo access]
    P -.->|leak| Y[Anyone who sees the logs]
    ST -.->|leak| Z[Anyone who can read the state]
```

| Leak point | Protection |
|---|---|
| Secret typed in `.tf` or committed `.tfvars` | Never. Pass at run time: `TF_VAR_x`, CI secrets, or read from Secrets Manager/SSM |
| Plan/apply output, CI logs | `sensitive = true` |
| **State file** (plain JSON!) | Ephemeral values + write-only arguments; encrypted, private, access-controlled backend |
| Saved plan files (`*.tfplan`) | Treat like state; never commit (see `.gitignore`) |

---

## 2. sensitive = true

```hcl
variable "api_key" {
  type      = string
  sensitive = true
}

output "api_key_from_ssm" {
  value     = data.aws_ssm_parameter.api_key.value
  sensitive = true
}
```

- Plan/apply show `(sensitive value)` instead of the text.
- An output that uses a sensitive value **must** also be `sensitive`, otherwise: `Output refers to sensitive values`.
- `terraform output api_key_from_ssm` still prints it (on purpose – you asked for it), and `terraform output -json` shows all values.
- ⚠ `sensitive` is **only masking**. The value is still in the state in plain text.

Passing the value at run time instead of writing it in a file:

```bash
export TF_VAR_api_key='abc123'     # Linux/macOS (a space before the command keeps it out of bash history if HISTCONTROL=ignorespace)
$env:TF_VAR_api_key = 'abc123'     # Windows PowerShell
```

---

## 3. Getting secrets out of the state: ephemeral values and write-only arguments

**Classic way** – the generated password ends up in the state:

```hcl
resource "random_password" "db_classic" {
  length = 20
}

resource "aws_secretsmanager_secret_version" "db_classic" {
  secret_id     = aws_secretsmanager_secret.db_classic.id
  secret_string = random_password.db_classic.result   # stored in state (twice!)
}
```

**Modern way (Terraform 1.10 ephemeral + 1.11 write-only):**

```hcl
ephemeral "random_password" "db_modern" {      # exists only during the run
  length = 20
}

resource "aws_secretsmanager_secret_version" "db_modern" {
  secret_id                = aws_secretsmanager_secret.db_modern.id
  secret_string_wo         = ephemeral.random_password.db_modern.result  # write-only: never saved
  secret_string_wo_version = var.secret_version                          # bump to rotate
}
```

| Term | Meaning |
|---|---|
| **Ephemeral resource** (`ephemeral "..."`) | Produces a value during plan/apply that is never written to plan or state |
| **Write-only argument** (`*_wo`) | Sent to the cloud API, never stored. Terraform cannot see the old value… |
| `*_wo_version` | …so you bump this number to tell Terraform "send a new value now" |

Other write-only arguments: `aws_db_instance.password_wo`, `aws_rds_cluster.master_password_wo` (check each resource's docs for `_wo` arguments). A database can then read its password directly from Secrets Manager at create time, and **no** password is in the state. Even simpler for RDS: `manage_master_user_password = true` – AWS generates and rotates the password itself.

---

## 4. Secrets Manager vs SSM Parameter Store

| | Secrets Manager | SSM Parameter Store (SecureString) |
|---|---|---|
| Cost | ~$0.40 per secret/month + API calls | Standard parameters free |
| Automatic rotation | Yes (built-in for RDS etc.) | No |
| Cross-account sharing | Resource policies | Limited |
| Size | 64 KB | 4 KB (standard) |
| Good for | DB passwords, API keys that rotate | Config values, simple secrets, feature flags |

Apps read them at runtime with their IAM role (EC2 instance profile, ECS task role, EKS Pod Identity) – the secret never appears in user data or environment files in Git.

---

## 5. Protecting the state file

Even with ephemeral values, state shows your whole architecture (IPs, ARNs, sometimes secrets of older resources). Your S3 backend from Module 08 should have:

- [x] **Block Public Access** on
- [x] **Encryption** (`encrypt = true`; SSE-S3 or SSE-KMS with a customer key for stricter access control)
- [x] **Versioning** – recover from a broken state
- [x] **Locking** – `use_lockfile = true`
- [x] **Least-privilege IAM** – only the pipeline role and a few admins can read/write; developers get plan-only roles
- [x] Optional: access logging / CloudTrail data events on the bucket
- [x] Never commit state, plans or `.terraform/` to Git

---

## 6. Static analysis – find problems before apply

| Tool | Finds | Install |
|---|---|---|
| `terraform fmt -check` | Formatting | built in |
| `terraform validate` | Syntax, wrong types, missing references | built in |
| **tflint** | Provider-specific errors (invalid instance types, deprecated syntax, unused variables, naming) | `winget install tflint` / `brew install tflint` / GitHub releases |
| **Checkov** | Security & compliance misconfigurations (public buckets, open SSH, unencrypted disks, IMDSv1…) | `pip install checkov` |
| **Trivy** | Same idea as Checkov (it replaced tfsec), also scans images and repos | `brew install trivy` / GitHub releases |

```mermaid
flowchart LR
    W[Write code] --> F[fmt] --> V[validate] --> TL[tflint] --> SC[checkov / trivy] --> PL[plan] --> R[Review] --> A[apply]
```

### tflint

`.tflint.hcl` (in the lab):

```hcl
plugin "terraform" {
  enabled = true
  preset  = "recommended"
}

plugin "aws" {
  enabled = true
  version = "0.44.0"   # check the releases page for the newest
  source  = "github.com/terraform-linters/tflint-ruleset-aws"
}
```

```bash
tflint --init      # download plugins
tflint             # lint the current folder
tflint --recursive # lint all sub-folders
```

### Checkov and Trivy

```bash
checkov -d .                         # scan the folder
checkov -d . --compact --quiet       # only failures, short
checkov -d . --skip-check CKV_AWS_18 # skip one rule (document why!)

trivy config .
```

Skipping a finding inside the code, with a reason:

```hcl
resource "aws_s3_bucket" "logs" {
  # checkov:skip=CKV_AWS_144: Cross-region replication not needed for lab logs
  bucket = "..."
}
```

Scanners report **possible** problems. Read each finding, then fix it or skip it with a written reason – never blindly skip everything.

---

## 7. Hands-on lab

### Step 1 – Deploy the secrets

```bash
cd terraform/labs/15-security
terraform version                  # must be 1.11+
export TF_VAR_api_key='demo-key-123'
terraform init
terraform plan
```

In the plan:

- `api_key` and the SSM `value` show `(sensitive value)`.
- `secret_string_wo` shows `(write-only attribute)`.

```bash
terraform apply
terraform output                    # api_key_from_ssm = <sensitive>
terraform output api_key_from_ssm   # prints the value (you asked explicitly)
```

### Step 2 – Look inside the state

```bash
terraform state pull > /tmp/state.json
grep -c '"result"' /tmp/state.json                    # random_password.db_classic result is there
grep -A2 'db_classic' /tmp/state.json | head          # classic secret_string in plain text
grep 'secret_string_wo' /tmp/state.json               # only "secret_string_wo_version": 1 – no password
rm /tmp/state.json
```

Compare both secrets in the Console (Secrets Manager → Retrieve secret value): both exist and work. Only the classic one leaked into the state.

### Step 3 – Rotate the modern secret

```bash
terraform apply -var='secret_version=2'
```

A new password is generated and sent; the state still has no password.

### Step 4 – Scan the insecure demo (do **not** apply it)

```bash
cd scan-demo
terraform init -backend=false
tflint --init && tflint
checkov -d . --compact
cd ..
```

Expected kinds of findings:

- tflint: `"t1.micro" is previous generation instance type`, variable without type
- Checkov: SSH open to `0.0.0.0/0`, unencrypted root volume, IMDSv1 allowed (`http_tokens = "optional"`), S3 bucket without public access block / encryption / versioning / logging, hard-coded secret

Fix 2–3 of them in the file and scan again.

### Cleanup

```bash
terraform destroy
unset TF_VAR_api_key
```

`recovery_window_in_days = 0` deletes the secrets immediately, so you can rerun the lab with the same names. (The default 7–30 day recovery window would block the name: `You can't create this secret because a secret with this name is already scheduled for deletion`.)

---

## 8. Common errors

| Error | Cause | Fix |
|---|---|---|
| `Output refers to sensitive values` | Output uses a sensitive value | Add `sensitive = true` to the output |
| `Unsupported block type "ephemeral"` / `Unsupported argument "secret_string_wo"` | Terraform < 1.11 or old AWS provider | Upgrade Terraform; `terraform init -upgrade` |
| `Ephemeral values are not valid for "secret_string"` | Ephemeral value in a normal argument | Use the `*_wo` argument |
| `secret with this name is already scheduled for deletion` | Secret deleted with a recovery window | Restore it, or `aws secretsmanager delete-secret --secret-id <name> --force-delete-without-recovery` |
| `var.api_key – Enter a value:` | `TF_VAR_api_key` not set in this shell | Export it again |
| `Failed to install plugin "aws"` (tflint) | No internet / GitHub rate limit | Retry; set `GITHUB_TOKEN` |

---

## Practice questions

1. Name four places a secret can leak in a Terraform workflow.
2. Does `sensitive = true` keep a value out of the state? What does it do?
3. What is an ephemeral resource? What is a write-only argument?
4. Why is `secret_string_wo_version` needed?
5. Secrets Manager or SSM Parameter Store for a database password that must rotate every 30 days? Why?
6. List five settings that protect an S3 state bucket.
7. What does tflint find that `terraform validate` cannot?
8. What is the difference between tflint and Checkov?
9. How do you skip a Checkov finding, and what must you add?
10. Why are `*.tfplan` files as sensitive as state files?
