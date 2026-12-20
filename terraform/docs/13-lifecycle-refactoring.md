# Module 13 – lifecycle, depends_on and Safe Refactoring (moved / removed)

**Goal:** control **how** Terraform creates, replaces and deletes resources, and rename or reorganize code **without** destroying real infrastructure.

**Lab code:** [`labs/13-lifecycle-refactoring`](../labs/13-lifecycle-refactoring) – only S3 buckets, a security group and helper resources (free).

---

## 1. Why this matters

By default Terraform:

- replaces a resource by **deleting first, then creating** the new one,
- deletes anything you remove from the code,
- overwrites any change made outside Terraform,
- treats a renamed resource block as "delete old + create new".

For a test bucket that is fine. For a production database it can be a disaster. The `lifecycle` block and `moved`/`removed` blocks let you control this.

```mermaid
flowchart TB
    C[Code change] --> P{terraform plan}
    P -->|update in place| U[~ update]
    P -->|argument forces replacement| R{create_before_destroy?}
    R -->|no - default| D1[delete old] --> N1[create new]
    R -->|yes| N2[create new] --> D2[delete old]
    P -->|resource removed / renamed| X{moved / removed block?}
    X -->|no| DEL[- destroy]
    X -->|moved| MV[state address changed<br/>nothing destroyed]
    X -->|removed, destroy=false| FG[forgotten by Terraform<br/>still exists in AWS]
```

---

## 2. The lifecycle meta-argument

| Setting | What it does | Typical use |
|---|---|---|
| `create_before_destroy = true` | On replacement: create new → switch → delete old | Security groups, launch templates, certificates – anything in use |
| `prevent_destroy = true` | Any plan that would delete it **fails** | Databases, state buckets, KMS keys |
| `ignore_changes = [tags, ...]` | Ignore drift in these arguments | Values changed by autoscaling, other tools or people |
| `replace_triggered_by = [ref]` | Replace this when the referenced thing changes | Restart a server when its config resource changes |
| `precondition { }` | Check **before** create/update | Validate inputs that depend on other values |
| `postcondition { }` | Check **after** create/update (`self.*`) | Verify the result is what you expected |

### create_before_destroy

```hcl
resource "aws_security_group" "web" {
  name_prefix = "lc-web-"          # a unique name each time
  description = var.sg_description # changing this forces replacement

  lifecycle {
    create_before_destroy = true
  }
}
```

Without it, deleting an SG that is still attached to an instance fails (`DependencyViolation`) or the server is briefly without a firewall. Use `name_prefix` (not `name`) – two resources with the same name cannot exist at the same time.

### prevent_destroy

```hcl
resource "aws_s3_bucket" "important" {
  bucket = "lc-important-${random_pet.suffix.id}"

  lifecycle {
    prevent_destroy = true
  }
}
```

```
Error: Instance cannot be destroyed
Resource aws_s3_bucket.important has lifecycle.prevent_destroy set, but the plan calls for this resource to be destroyed.
```

It protects against `terraform destroy` **and** against accidental replacements. It does **not** protect against deleting the resource in the Console, or against someone deleting the whole block from the code (then the setting is gone too). For real protection add AWS-side settings as well (deletion protection, bucket policies, backups).

### ignore_changes

```hcl
resource "aws_s3_bucket" "data" {
  tags = { Owner = "platform-team" }

  lifecycle {
    ignore_changes = [tags]   # or ignore_changes = all
  }
}
```

Classic example: an Auto Scaling group's `desired_capacity` is changed by the autoscaler – without `ignore_changes`, every `apply` would reset it.

⚠ The argument is ignored completely – also when **you** change it in code. Use it narrowly.

### replace_triggered_by

```hcl
resource "terraform_data" "app_version" {
  input = var.app_version
}

resource "random_id" "deployment_id" {
  byte_length = 4

  lifecycle {
    replace_triggered_by = [terraform_data.app_version]
  }
}
```

`terraform_data` is a built-in resource that just stores a value – perfect as a trigger. (It replaces the older `null_resource`.)

### precondition and postcondition

```hcl
lifecycle {
  precondition {
    condition     = length("lc-${var.bucket_purpose}-${random_pet.suffix.id}") <= 63
    error_message = "S3 bucket names can be at most 63 characters."
  }
  postcondition {
    condition     = self.region == "ap-south-1"
    error_message = "The bucket was not created in ap-south-1."
  }
}
```

| | `variable` validation | precondition | postcondition |
|---|---|---|---|
| Can use | Only that variable (and since 1.9 other variables) | Anything: other resources, data sources, locals | `self` – the result after apply |
| Runs | At plan start | Before the resource is created/changed | After create/change |

> Reminder from Module 09: conditions do **not** run during `terraform destroy`.

---

## 3. depends_on – explicit ordering

Terraform builds its order from **references**: if B uses `A.id`, A is created first. When there is a real dependency but no reference, add `depends_on`:

```hcl
resource "aws_s3_object" "readme" {
  bucket  = aws_s3_bucket.data.id
  key     = "README.txt"
  content = "Uploaded after versioning was enabled."

  depends_on = [aws_s3_bucket_versioning.data]
}
```

Other real cases: an EC2 instance whose script calls an API that needs an IAM policy attached first; an app that needs a NAT Gateway route before it boots.

Use it rarely – a reference is always clearer. `depends_on` also makes plans more conservative (more values become "known after apply").

See the graph: `terraform graph | dot -Tpng > graph.png` (needs Graphviz), or just read the plan order.

---

## 4. Refactoring without destroying

### moved – rename or move a resource (Terraform 1.1+)

You rename `aws_s3_bucket.data` to `aws_s3_bucket.app_data`. Without help, Terraform plans **destroy data + create app_data** – data lost. Add:

```hcl
moved {
  from = aws_s3_bucket.data
  to   = aws_s3_bucket.app_data
}
```

Plan: `aws_s3_bucket.data has moved to aws_s3_bucket.app_data` – 0 to destroy.

`moved` also works for:

| Change | Example |
|---|---|
| Into a module | `from = aws_instance.web` → `to = module.web.aws_instance.this` |
| count → for_each | `from = aws_instance.web[0]` → `to = aws_instance.web["web1"]` |
| Rename a module call | `from = module.app` → `to = module.frontend` |

Keep `moved` blocks in the code for a while (other workspaces/teammates may not have applied yet), then delete them.

### removed – stop managing without deleting (Terraform 1.7+)

```hcl
removed {
  from = aws_s3_bucket.logs

  lifecycle {
    destroy = false
  }
}
```

Plan: `will no longer be managed by Terraform` – the bucket stays in AWS. Use it when moving a resource to another project (then `import` it there) or handing it over to another team.

These blocks are the **reviewed, code-based** replacements for `terraform state mv` and `terraform state rm`: they show up in the plan and in Git history.

---

## 5. Hands-on lab

### Step 1 – Create

```bash
cd terraform/labs/13-lifecycle-refactoring
terraform init
terraform apply
```

Creates 3 buckets, versioning, one object, a security group, `terraform_data` and `random_id`.

### Step 2 – lifecycle behaviours

1. **prevent_destroy:** `terraform destroy` → fails with `Instance cannot be destroyed`. Nothing is deleted.
2. **ignore_changes:** in the S3 Console open the `lc-data-…` bucket → Properties → Tags → add `CostCenter = 123`. Run `terraform plan` → **No changes**.
3. **create_before_destroy:**
   ```bash
   terraform apply -var='sg_description=Web SG version 2'
   ```
   Watch the order in the output: `Creating...` the new SG first, then `Destroying...` the old one (`-/+` is shown as `+/-`).
4. **replace_triggered_by:**
   ```bash
   terraform apply -var='app_version=1.1.0'
   ```
   `random_id.deployment_id` is replaced → `deployment_id` output changes.
5. **precondition:** `terraform plan -var='bucket_purpose=a-very-long-purpose-name-that-will-break-the-limit-for-sure'` → the custom error message.

### Step 3 – depends_on

Look at the apply output of Step 1: `aws_s3_bucket_versioning.data` finished **before** `aws_s3_object.readme` started.

### Step 4 – Rename with moved

1. In `buckets.tf` rename `resource "aws_s3_bucket" "data"` to `"app_data"`, and update the 3 references (`aws_s3_bucket.data.id` in versioning and object, `.bucket` in `outputs.tf`).
2. `terraform plan` → **without** `moved`: `1 to add, 1 to destroy` (stop – don't apply!).
3. `cp steps/moved.tf.step moved.tf`
4. `terraform plan` → `has moved to aws_s3_bucket.app_data`, `0 to destroy`.
5. `terraform apply`

### Step 5 – Forget a resource with removed

1. Delete the whole `resource "aws_s3_bucket" "logs"` block (and the `variable "bucket_purpose"` if you like) and the `logs = ...` line in `outputs.tf`.
2. `cp steps/removed.tf.step removed.tf`
3. `terraform plan` → `will no longer be managed by Terraform`, `0 to destroy`.
4. `terraform apply`
5. `aws s3 ls | grep lc-logs` → the bucket still exists; `terraform state list` → it is gone from the state.

### Cleanup

```bash
# 1. allow deletion of the protected bucket
#    buckets.tf: prevent_destroy = false
terraform destroy

# 2. the "logs" bucket is no longer managed – delete it yourself
aws s3 rb s3://lc-logs-<suffix> --force
```

---

## 6. Common errors

| Error | Cause | Fix |
|---|---|---|
| `Instance cannot be destroyed` | `prevent_destroy = true` | Intended. Change to `false` only when you really want to delete |
| `InvalidGroup.Duplicate` with `create_before_destroy` | Fixed `name` – old and new SG cannot coexist | Use `name_prefix` |
| Cycle error after adding `create_before_destroy` | Dependencies must also be create-before-destroy | Terraform applies it to dependencies automatically; check for `depends_on` loops |
| `Moved object still exists` | Both the old block and the `moved` block exist | Remove/rename the old resource block |
| `Removed resource still exists` | The `removed` block and the resource block are both in the code | Delete the resource block |
| `Ambiguous move statements` | Two `moved` blocks with the same `from` | Keep one |
| Changes in code not applied | Argument is in `ignore_changes` | Remove it from the list temporarily |

---

## Practice questions

1. What is Terraform's default order when a resource must be replaced?
2. Why does `create_before_destroy` usually need `name_prefix`?
3. Name two situations `prevent_destroy` does **not** protect against.
4. Give a real example where `ignore_changes` is needed.
5. What is `terraform_data` used for?
6. Difference between a precondition and a variable validation?
7. When is `depends_on` needed, and why should it be rare?
8. You rename a resource block. What happens without a `moved` block? With one?
9. How do you move a resource from count to for_each without recreating it?
10. What is the difference between `removed { lifecycle { destroy = false } }` and deleting the block?
