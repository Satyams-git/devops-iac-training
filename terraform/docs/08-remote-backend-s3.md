# Module 08 – Remote Backend with S3 (Native State Locking)

**Goal:** move the state file from your laptop to an S3 bucket, protect it with versioning and encryption, and prove that state locking stops two people from applying at the same time.

**Lab code:** [`labs/08-remote-backend`](../labs/08-remote-backend) – `backend-setup/` (the bucket) and `main-project/` (the EC2 project).

---

## Part 1 – Theory

### 1. What the state file does

- **Tracks infrastructure:** Terraform knows what already exists, so a second apply does not create it again.
- **Drives the plan:** `terraform plan` compares code, state and the real cloud.
- **Remembers dependencies:** so `destroy` deletes things in the right order.

### 2. Problems with local state

| Problem | Description |
|---|---|
| Inconsistency | Everyone has their own copy; one person's change is invisible to the others |
| No collaboration | No single source of truth for the team |
| Data loss | Laptop dies or the file is deleted → the state is gone |
| No locking | Two people applying together can corrupt the state |
| Security | Secrets in plain text on a laptop |

### 3. Remote backend

A **remote backend** stores the state in a central, shared and secure place. On AWS the usual choice is **Amazon S3**.

From **Terraform 1.10**, the S3 backend also does **state locking by itself** (`use_lockfile = true`) using S3 conditional writes. Before that, a separate DynamoDB table was required; DynamoDB locking is now **deprecated** (see Part 4).

```mermaid
sequenceDiagram
    participant U as terraform apply
    participant S3 as S3 bucket
    participant AWS as AWS resources
    U->>S3: create terraform.tfstate.tflock (lock)
    alt lock already exists
      S3-->>U: PreconditionFailed → "Error acquiring the state lock"
    end
    U->>S3: read terraform.tfstate
    U->>AWS: create / update / delete
    U->>S3: write new terraform.tfstate (new version)
    U->>S3: delete .tflock (release lock)
```

### 4. Why S3

- **Durability:** designed for 99.999999999% (11 nines) durability.
- **Versioning:** every state write is kept as a version, so a bad apply can be rolled back.
- **Native locking:** one apply at a time.
- **Encryption:** server-side encryption protects secrets in the state.
- **Access control:** IAM decides who can read or write the state.
- **Cost:** a state file is a few kilobytes; the cost is close to zero.

Paths inside the bucket:

```
s3://tf-state-yourname-2026/global/statefile/terraform.tfstate
s3://tf-state-yourname-2026/global/statefile/terraform.tfstate.tflock   (only during an operation)
```

### 5. When a remote backend is required

- More than one person works on the same infrastructure.
- Terraform runs in CI/CD (GitHub Actions, Jenkins, GitLab CI).
- Several environments or regions: one bucket, different `key` paths.
- Disaster recovery: a new machine only needs `terraform init`.
- Audit: versions show what changed and when.

---

## Part 2 – Hands-on

**Prerequisites:** Terraform **1.10+** (`terraform -version`), AWS CLI configured, S3 and EC2 permissions.

### Folder layout

```
08-remote-backend/
├── main-project/          # the EC2 project whose state we will move
│   ├── main.tf
│   ├── variable.tf
│   ├── ec2.tf
│   ├── webscript.sh
│   └── mykey, mykey.pub   # you generate these
└── backend-setup/         # creates the S3 bucket (its own small project)
    ├── terraform.tf
    ├── providers.tf
    └── s3.tf
```

Terraform reads only the `.tf` files of the **current** folder, so the two projects are independent.

### Step 1 – Build the main project with **local** state

```bash
cd main-project
ssh-keygen -t ed25519 -f mykey -N ""
terraform init
terraform apply
```

`main-project` creates two Ubuntu instances with `for_each` (Module 06) and an nginx page. A local `terraform.tfstate` now exists in the folder – this is what we will move.

### Step 2 – Create the state bucket (`backend-setup/`)

The bucket lives in its **own** project. A project cannot create the bucket that stores its own state (chicken-and-egg problem).

`s3.tf`:

```hcl
resource "aws_s3_bucket" "remote_s3" {
  bucket = "tf-state-yourname-2026" # CHANGE "yourname": S3 bucket names are globally unique

  # Lab only: on destroy, delete all objects in the bucket (including old versions).
  # Remove this in production.
  force_destroy = true

  tags = {
    Name = "tf-state-yourname-2026"
  }
}

# Keep an old version of every state change
resource "aws_s3_bucket_versioning" "remote_s3_versioning" {
  bucket = aws_s3_bucket.remote_s3.id
  versioning_configuration {
    status = "Enabled"
  }
}

# Encrypt objects at rest (SSE-S3 / AES256)
resource "aws_s3_bucket_server_side_encryption_configuration" "tf_state_encryption" {
  bucket = aws_s3_bucket.remote_s3.id
  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

# The bucket can never become public
resource "aws_s3_bucket_public_access_block" "remote_s3_block" {
  bucket                  = aws_s3_bucket.remote_s3.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}
```

| Resource | Purpose |
|---|---|
| `aws_s3_bucket` | The bucket. `force_destroy` only to make lab cleanup easy |
| `aws_s3_bucket_versioning` | Every state write is a new version → restore after mistakes |
| `aws_s3_bucket_server_side_encryption_configuration` | Encryption at rest (S3 already encrypts by default; this makes it explicit and reviewable) |
| `aws_s3_bucket_public_access_block` | Blocks any public access, even by accident |

```bash
cd ../backend-setup
terraform init
terraform apply      # Apply complete! Resources: 4 added
aws s3 ls | grep tf-state
aws s3api get-bucket-versioning --bucket tf-state-yourname-2026   # "Status": "Enabled"
```

### Step 3 – Point the main project at S3 and migrate

In `main-project/main.tf`, add the backend block (the lab file has it commented out – uncomment it and use **the same bucket name**):

```hcl
terraform {
  required_version = ">= 1.10.0"

  backend "s3" {
    bucket       = "tf-state-yourname-2026"
    key          = "global/statefile/terraform.tfstate"
    region       = "ap-south-1"
    use_lockfile = true
    encrypt      = true
  }

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }
}
```

| Field | Meaning |
|---|---|
| `bucket` | The bucket from Step 2 – identical name |
| `key` | Path of the state object inside the bucket |
| `region` | Region of the bucket |
| `use_lockfile` | S3 native locking; lock object is `<key>.tflock` |
| `encrypt` | Store the state encrypted |

> The backend block **cannot use variables**. Values are written literally, or supplied at init time: `terraform init -backend-config="bucket=..."` (partial configuration).

Migrate the existing state:

```bash
cd ../main-project
terraform init -migrate-state
```

```
Do you want to copy existing state to the new backend?
  Enter a value: yes

Successfully configured the backend "s3"!
```

**`-migrate-state` vs `-reconfigure` – a very common confusion:**

| Command | What it does | When |
|---|---|---|
| `terraform init -migrate-state` | **Copies** the existing state to the new backend | Moving from local to S3 (now) |
| `terraform init -reconfigure` | **Ignores** the old state; starts with whatever is in the new backend | Only when you do not need the old state |

> If you use `-reconfigure` here by mistake, the S3 state is empty and the next apply tries to create everything again: `InvalidKeyPair.Duplicate`, `InvalidGroup.Duplicate`.

Verify:

```bash
aws s3 ls s3://tf-state-yourname-2026/global/statefile/
terraform state list        # now read from S3
```

The local `terraform.tfstate` is now empty and can be deleted.

### Step 4 – Apply with the remote backend and see versions

```bash
terraform apply     # "No changes" – same infrastructure, state just moved
```

Change a tag, apply again, then list the versions:

```bash
aws s3api list-object-versions --bucket tf-state-yourname-2026 \
  --prefix global/statefile/terraform.tfstate \
  --query "Versions[].{Version:VersionId,Time:LastModified}"
```

Every apply adds a version.

### Step 5 – Prove that locking works

Open **two terminals** in `main-project`.

Terminal 1:

```bash
terraform apply     # no -auto-approve; when it asks for "yes", WAIT
```

Terminal 2, at the same time:

```bash
terraform plan
```

```
Error: Error acquiring the state lock

Error message: operation error S3: PutObject, ... PreconditionFailed
Lock Info:
  ID:        3f5c8f2e-xxxx-xxxx-xxxx-xxxxxxxxxxxx
  Path:      tf-state-yourname-2026/global/statefile/terraform.tfstate
  Operation: OperationTypeApply
  Who:       student@laptop
```

While Terminal 1 waits, list the bucket:

```bash
aws s3 ls s3://tf-state-yourname-2026/global/statefile/
# terraform.tfstate
# terraform.tfstate.tflock
```

Type `yes` in Terminal 1. When it finishes, list again – the `.tflock` object is gone.

### Step 6 – Verification

| Check | Command | Expected |
|---|---|---|
| State in S3 | `aws s3 ls s3://<bucket>/global/statefile/` | `terraform.tfstate` |
| Lock during apply | same command while apply waits | `terraform.tfstate.tflock` |
| Lock released | same command after apply | no `.tflock` |
| Concurrency | plan in a second terminal | "Error acquiring the state lock" |
| Versioning | `aws s3api list-object-versions ...` | one version per apply |

### Step 7 – Cleanup (order matters)

```bash
cd main-project && terraform destroy      # 1. the EC2 project
cd ../backend-setup && terraform destroy  # 2. the bucket (force_destroy removes all versions)
```

> Without `force_destroy`, deleting a versioned bucket is hard: `aws s3 rm --recursive` removes only current objects; old versions and delete markers remain and you get `BucketNotEmpty`. Then use the Console's **Empty** button first.

---

## Part 3 – Common errors

| Error | Cause | Fix |
|---|---|---|
| `BucketAlreadyExists` | Name taken by someone else | Change the name in `s3.tf` **and** in the backend block |
| `Backend initialization required` / `Backend configuration changed` | Backend block added or changed without init | `terraform init -migrate-state` (keep state) or `-reconfigure` (start fresh) |
| `S3 bucket "..." does not exist` | Bucket not created, or a typo | Apply `backend-setup` first; compare names character by character |
| `Error acquiring the state lock` (nobody else running) | A previous run crashed (Ctrl+C, network, sleep) and left the lock | `terraform force-unlock <LOCK_ID>` – only if you are **sure** no one else is running |
| `An argument named "use_lockfile" is not expected here` | Terraform older than 1.10 | Upgrade Terraform |
| `Package 'nginx' has no installation candidate` / `apt-get: command not found` | Script does not match the OS | Ubuntu → `apt-get`; Amazon Linux 2023 → `dnf` |

---

## Part 4 – Legacy: DynamoDB locking

Before Terraform 1.10, S3 could not lock, so a DynamoDB table held the lock. It is **deprecated**, but you will meet it in older projects and in interviews. The lab includes `dynamodb-legacy.tf.optional` for reference.

```hcl
resource "aws_dynamodb_table" "tf_lock_table" {
  name         = "tf-lock-table"
  billing_mode = "PAY_PER_REQUEST"
  hash_key     = "LockID" # this exact name is required

  attribute {
    name = "LockID"
    type = "S"
  }
}
```

```hcl
backend "s3" {
  bucket         = "tf-state-yourname-2026"
  key            = "global/statefile/terraform.tfstate"
  region         = "ap-south-1"
  dynamodb_table = "tf-lock-table" # deprecated argument
  encrypt        = true
}
```

**Migrating an old project**

1. Add `use_lockfile = true` next to `dynamodb_table` (both can work together).
2. `terraform init -reconfigure` (same state location, so nothing to copy).
3. When every person and pipeline uses Terraform 1.10+, remove `dynamodb_table` and delete the table.

| | S3 native locking | DynamoDB locking |
|---|---|---|
| Terraform version | 1.10+ | Any |
| Extra resource | None | DynamoDB table |
| Argument | `use_lockfile = true` | `dynamodb_table = "..."` |
| Where the lock is | `.tflock` object in S3 | Item in the table |
| Status | Recommended | Deprecated |

---

## Recap

| Concept | Meaning |
|---|---|
| S3 backend | Stores the state centrally |
| Versioning | Old state versions for recovery |
| `use_lockfile = true` | One operation at a time |
| `encrypt = true` | State encrypted in S3 |
| `init -migrate-state` | Copy existing state to the new backend |
| `init -reconfigure` | Reset backend settings, ignore old state |
| `force-unlock <ID>` | Remove a stale lock |

---

## Practice questions

1. List three problems of local state in a team.
2. Why must the state bucket be created by a separate project?
3. Why can't you use `var.bucket_name` inside the `backend "s3"` block? What is the alternative?
4. What is the difference between `init -migrate-state` and `init -reconfigure`? What goes wrong if you pick the wrong one here?
5. Describe what happens in S3 during `terraform apply` when `use_lockfile = true`.
6. A colleague's laptop crashed mid-apply and the lock remains. What do you check before running `force-unlock`?
7. How do you restore the previous state version after a bad apply?
8. How would you migrate an old project from DynamoDB locking to S3 native locking?
