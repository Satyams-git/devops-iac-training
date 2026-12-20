# Module 16 – Terraform CI/CD with GitHub Actions and OIDC

**Goal:** run Terraform from a pipeline instead of laptops: every pull request gets an automatic **plan**, merging to `main` runs **apply** after a human approval, and GitHub logs in to AWS with **OIDC** – no access keys stored anywhere.

**Lab code:** [`labs/16-cicd-github-actions`](../labs/16-cicd-github-actions)

| Folder | Run by | Creates |
|---|---|---|
| `oidc-bootstrap/` | **You**, once, from your laptop | GitHub OIDC provider, IAM role, state bucket |
| `infra/` | **The pipeline** | One S3 bucket (the "application infrastructure") |
| `workflow/terraform.yml` | – | The GitHub Actions workflow to copy into `.github/workflows/` |

Cost: free (S3 + IAM). Needs: a GitHub account and your own copy of this repository.

---

## 1. Why a pipeline?

| Terraform from laptops | Terraform from a pipeline |
|---|---|
| "Works on my machine" – different Terraform/provider versions | Same versions every run |
| Nobody sees the plan before apply | Plan is visible on every pull request |
| Admin access keys on many laptops | Short-lived credentials for one role |
| Who changed prod and when? | Every change = a reviewed PR + a pipeline log |
| Two people apply at the same time | One pipeline, `concurrency` + state locking |

This workflow is often called **GitOps for infrastructure**: Git is the single source of truth, and only the pipeline changes real infrastructure.

---

## 2. The flow

```mermaid
sequenceDiagram
    actor Dev as Developer
    participant GH as GitHub
    participant GA as GitHub Actions
    participant STS as AWS STS
    participant AWS as AWS (S3 state + resources)

    Dev->>GH: push branch, open Pull Request
    GH->>GA: trigger: pull_request
    GA->>GA: fmt -check, init, validate, tflint
    GA->>STS: OIDC token (repo:owner/repo:pull_request)
    STS-->>GA: temporary credentials (1 hour)
    GA->>AWS: terraform plan
    GA-->>GH: plan in the job summary
    Dev->>GH: review + merge to main
    GH->>GA: trigger: push to main
    GA->>GA: plan again (this is the plan that will be applied)
    GA-->>Dev: waiting for approval (environment "production")
    Dev->>GA: Approve
    GA->>STS: OIDC token (environment:production)
    GA->>AWS: terraform apply tfplan
```

---

## 3. OIDC: logging in without access keys

The old way: create an IAM user, store `AWS_ACCESS_KEY_ID` / `AWS_SECRET_ACCESS_KEY` as GitHub secrets. Those keys never expire; if they leak, anyone can use them.

**OIDC (OpenID Connect):**

1. GitHub issues a signed **token** for each workflow run. It says *which repo, branch, environment* the run belongs to.
2. AWS trusts GitHub's token issuer (`token.actions.githubusercontent.com`) – configured once as an **IAM OIDC identity provider**.
3. The workflow calls `sts:AssumeRoleWithWebIdentity` with the token.
4. The role's **trust policy** checks the token's claims (`aud`, `sub`) and returns credentials valid for about an hour.

The `sub` (subject) claim looks like:

| Trigger | `sub` |
|---|---|
| Push to main | `repo:OWNER/REPO:ref:refs/heads/main` |
| Pull request | `repo:OWNER/REPO:pull_request` |
| Job with `environment: production` | `repo:OWNER/REPO:environment:production` |

Trust policy in `oidc-bootstrap/main.tf`:

```hcl
data "aws_iam_policy_document" "trust" {
  statement {
    actions = ["sts:AssumeRoleWithWebIdentity"]

    principals {
      type        = "Federated"
      identifiers = [local.oidc_provider_arn]
    }

    condition {
      test     = "StringEquals"
      variable = "token.actions.githubusercontent.com:aud"
      values   = ["sts.amazonaws.com"]
    }

    condition {
      test     = "StringLike"
      variable = "token.actions.githubusercontent.com:sub"
      values = [
        "repo:${local.repo}:ref:refs/heads/main",
        "repo:${local.repo}:pull_request",
        "repo:${local.repo}:environment:production",
      ]
    }
  }
}
```

⚠ **Never** use `repo:*` or leave out the `sub` condition – then *any* GitHub repository in the world could assume your role.

**Least privilege:** the role in the lab may only manage buckets named `cicd-demo-*` and its own state object. Real setups often use two roles: a **read-only plan role** for pull requests and a **write apply role** only for `environment:production`.

---

## 4. The workflow, explained

`workflow/terraform.yml` (key parts):

```yaml
on:
  pull_request:
    branches: [main]
    paths: ["terraform/labs/16-cicd-github-actions/infra/**"]
  push:
    branches: [main]
    paths: ["terraform/labs/16-cicd-github-actions/infra/**"]

permissions:
  id-token: write   # allow the job to request an OIDC token
  contents: read

concurrency:
  group: terraform-${{ github.ref }}
  cancel-in-progress: false   # never kill a running apply
```

| Part | Why |
|---|---|
| `paths:` | Run only when Terraform code changed |
| `permissions: id-token: write` | Without it, OIDC fails: `Credentials could not be loaded` |
| `concurrency` | Two runs never touch the same state at once (state lock is the second safety net) |
| `aws-actions/configure-aws-credentials` with `role-to-assume` | OIDC login – no keys |
| `terraform fmt -check` | Fails the PR if code is not formatted |
| `tflint` | Provider-specific checks (Module 15) |
| `plan -out=tfplan` + upload artifact | The **same** plan that was shown is applied – no surprises |
| `.terraform.lock.hcl` uploaded with the plan | Apply uses exactly the provider versions the plan used |
| `environment: production` | The job pauses until a required reviewer approves |
| `terraform_wrapper: false` | Plain Terraform output, exit codes behave normally |

Good additions for real projects: Checkov/Trivy step, posting the plan as a PR comment, `terraform plan -detailed-exitcode` to detect drift on a nightly schedule, separate workflows per environment folder.

---

## 5. Hands-on lab

### Step 1 – Your own repository

Push this training repository to **your** GitHub account (or fork it). Note `OWNER` (your user name) and `REPO`.

### Step 2 – Bootstrap OIDC (laptop, once)

```bash
cd terraform/labs/16-cicd-github-actions/oidc-bootstrap
cp terraform.tfvars.example terraform.tfvars
# edit: github_owner, github_repo, your_name
terraform init
terraform apply
terraform output
```

```
role_arn     = "arn:aws:iam::123456789012:role/github-actions-terraform"
state_bucket = "cicd-tf-state-yourname-2026"
```

If apply fails with `EntityAlreadyExists: Provider with url https://token.actions.githubusercontent.com already exists`, your account already has the provider: set `create_oidc_provider = false` and apply again.

In the IAM Console → Identity providers you now see `token.actions.githubusercontent.com`; Roles → `github-actions-terraform` → Trust relationships shows your repo conditions.

### Step 3 – Configure GitHub

1. Repo → **Settings → Secrets and variables → Actions → New repository secret**: `AWS_ROLE_ARN` = the `role_arn` output. (It is not really secret, but keeps the account ID out of logs.)
2. **Settings → Environments → New environment** `production` → **Required reviewers** → add yourself.

### Step 4 – Prepare the infra code

- `infra/backend.tf` → `bucket` = your `state_bucket` output
- `infra/main.tf` → `your_name` default = your name (lower case)

Copy the workflow to the place GitHub reads it:

```bash
mkdir -p .github/workflows      # in the repository root
cp terraform/labs/16-cicd-github-actions/workflow/terraform.yml .github/workflows/terraform.yml
git add .github terraform/labs/16-cicd-github-actions/infra
git commit -m "Add Terraform pipeline"
git push origin main
```

This push to main already runs the pipeline: plan → waits for approval → apply. Approve it in **Actions → the run → Review deployments → Approve**.

### Step 5 – A change through a pull request

```bash
git checkout -b add-tag
# infra/main.tf: add  Owner = "yourname"  to the bucket tags
git commit -am "Add owner tag"
git push -u origin add-tag
```

Open a pull request on GitHub:

- The **plan** job runs; open its **Summary** → `~ update in-place` with the new tag.
- Break formatting on purpose (extra spaces before `=`), push → `terraform fmt -check` fails the PR. Fix with `terraform fmt`, push again.

Merge the PR → the push to `main` triggers plan + apply → approve → the tag appears on the bucket.

### Step 6 – See OIDC at work

In the run log of **Configure AWS credentials**: no keys anywhere. In CloudTrail → Event history → filter `AssumeRoleWithWebIdentity` – you see the role session created by GitHub.

### Cleanup

```bash
# 1. pipeline-managed bucket (from your laptop, with your admin credentials)
cd terraform/labs/16-cicd-github-actions/infra
terraform init
terraform destroy

# 2. OIDC role, provider, state bucket
cd ../oidc-bootstrap
terraform destroy
```

Also delete `.github/workflows/terraform.yml` (or disable the workflow in the Actions tab), the `AWS_ROLE_ARN` secret and the `production` environment. If `create_oidc_provider = false`, the existing provider is left untouched.

---

## 6. Common errors

| Error | Cause | Fix |
|---|---|---|
| `Credentials could not be loaded, please check your action inputs: Could not load credentials from any providers` | Missing `permissions: id-token: write` | Add it at workflow or job level |
| `Not authorized to perform sts:AssumeRoleWithWebIdentity` | `sub` in the token does not match the trust policy (wrong owner/repo, branch, or environment name; case matters) | Compare the run's repo/branch/environment with the trust policy conditions |
| `EntityAlreadyExists` for the OIDC provider | One provider per URL per account | `create_oidc_provider = false` |
| `AccessDenied` on `s3:CreateBucket` | Bucket name not `cicd-demo-*` (role is restricted) | Keep the naming rule, or widen the policy |
| `S3 bucket does not exist` during init | `backend.tf` still has `yourname` | Put the `state_bucket` output there |
| `terraform fmt -check` fails | Unformatted files | `terraform fmt -recursive` locally, commit |
| `Saved plan is stale` in apply | State changed between plan and apply | Re-run the workflow |
| Workflow does not start | File not in `.github/workflows/`, or `paths:` filter not matched | Move the file; change a file under `infra/` |
| Apply job waits forever | Nobody approved the environment | Actions → run → Review deployments |

---

## Practice questions

1. Why is a pipeline safer than running `terraform apply` from laptops?
2. Explain OIDC in 4 steps. Why is it better than storing access keys as secrets?
3. What is the `sub` claim, and what does it look like for a pull request?
4. What happens if the trust policy has no `sub` condition?
5. Why does the workflow need `permissions: id-token: write`?
6. Why is the plan saved and uploaded instead of running `terraform apply` directly?
7. How does `environment: production` add a manual approval?
8. What does `concurrency` protect against?
9. Why would you use separate roles for plan and apply?
10. How could the same pipeline detect drift every night?
