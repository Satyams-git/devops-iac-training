# Module 07 – State Management and Import

**Goal:** understand the state file, detect drift, rename and remove resources safely, and bring an existing (manually created) EC2 instance under Terraform control.

**Lab code:** [`labs/07-state-import`](../labs/07-state-import)

---

## Part A – Terraform state

### 1. Why state matters

Every `terraform apply` writes `terraform.tfstate`. It records:

- which resources Terraform created
- their real IDs in AWS (for example `i-0f1a7b6c58a11b2e4`)
- their current attribute values
- which resource depends on which

Terraform decides what to do by comparing **code ↔ state ↔ real cloud**. If the state file is lost, Terraform no longer knows what it built: the next apply tries to create everything again, which causes duplicates or "already exists" errors.

```mermaid
flowchart LR
    Code[.tf code<br/>desired] --> P{terraform plan}
    State[(terraform.tfstate<br/>what Terraform knows)] --> P
    Cloud[(AWS<br/>what really exists)] -- refresh --> P
    P --> Diff[create / update / destroy]
```

Use the project from Module 03 or 04 for Part A (it has `aws_key_pair.my_key`, `aws_security_group.ec2_sg`, `aws_instance.my_ec2`).

### 2. State commands

| Command | Purpose |
|---|---|
| `terraform show` | Human-readable view of the whole state |
| `terraform state list` | Every resource the state tracks |
| `terraform state show <address>` | All attributes of one resource |
| `terraform plan -refresh-only` | Show what changed in the cloud, without changing anything |
| `terraform apply -refresh-only` | Save the real cloud values into the state |
| `moved {}` block / `terraform state mv` | Rename a resource address without recreating it |
| `removed {}` block / `terraform state rm` | Stop managing a resource without deleting it |
| `import {}` block | Adopt an existing resource |

> `terraform refresh` is **deprecated**. Use `terraform plan -refresh-only` (preview) and `terraform apply -refresh-only` (save).

### 3. Hands-on: read the state

```bash
terraform state list
```

```
data.aws_ami.ubuntu
aws_instance.my_ec2
aws_key_pair.my_key
aws_security_group.ec2_sg
```

Entries starting with `data.` are data sources (read, not created).

```bash
terraform state show aws_instance.my_ec2
```

```
# aws_instance.my_ec2:
resource "aws_instance" "my_ec2" {
    ami           = "ami-0xxxxxxxxxxxxxxxx"
    arn           = "arn:aws:ec2:ap-south-1:123456789012:instance/i-0f1a7b6c58a11b2e4"
    instance_type = "t3.micro"
    public_ip     = "13.233.55.120"
    subnet_id     = "subnet-04fd45e8d5f64f10"
    ...
}
```

### 4. Drift detection

**Drift** means someone changed or deleted a resource outside Terraform (for example in the Console).

**Demo:** terminate your instance from the AWS Console. The state still lists it.

```bash
terraform plan -refresh-only
```

```
Note: Objects have changed outside of Terraform

  # aws_instance.my_ec2 has been deleted
  - resource "aws_instance" "my_ec2" { ... }

This is a refresh-only plan, so Terraform will not take any actions to undo these.
```

```bash
terraform apply -refresh-only   # type "yes" – the instance is removed from the state
terraform plan                  # now: aws_instance.my_ec2 will be created
```

> A normal `terraform plan` also refreshes first, so it would show the same "will be created". The value of `-refresh-only` is that you can **look at the drift first**, without changing anything.

### 5. Inside the state file

`terraform.tfstate` is JSON:

```json
{
  "version": 4,
  "terraform_version": "1.17.3",
  "resources": [
    {
      "mode": "managed",
      "type": "aws_instance",
      "name": "my_ec2",
      "instances": [
        { "attributes": { "id": "i-0f1a7b6c58a11b2e4", "instance_type": "t3.micro" } }
      ]
    }
  ]
}
```

**Rules**

- The state can contain secrets in **plain text** (passwords, keys, private IPs).
- Never edit it by hand; use `terraform state` commands or `moved`/`removed`/`import` blocks.
- Never commit it to Git (`*.tfstate` is in `.gitignore`).
- Teams keep state in a remote backend: S3 with locking (Module 08).
- `terraform.tfstate.backup` is the previous version, written before each apply.

### 6. Rename and remove safely

**Rename** – you change `my_ec2` to `web_ec2` in the code. Without help, Terraform plans to destroy the old one and create a new one. A `moved` block tells Terraform it is the same object:

```hcl
moved {
  from = aws_instance.my_ec2
  to   = aws_instance.web_ec2
}
```

The plan now says `has moved to` and destroys nothing.

**Stop managing** – the resource stays in AWS, but Terraform forgets it:

```hcl
# Terraform 1.7+: reviewable in Git, shown in the plan
removed {
  from = aws_instance.my_ec2
  lifecycle {
    destroy = false
  }
}
```

Older one-off way: `terraform state rm aws_instance.my_ec2`.

---

## Part B – Import an existing EC2 instance

### 1. Concept

Someone created an instance by hand in the Console. Terraform does not manage it because it is not in the state. Goal: bring it under Terraform control **without deleting or recreating it**.

Since Terraform 1.5 you write two things:

1. an **`import` block** – "connect this AWS ID to this Terraform address"
2. a **`resource` block** – the code for that instance, which must **match** what exists in AWS

> **Before this lab, destroy all previous labs.** Their resources already belong to other state files; importing one of them would mean two projects manage the same server. Always import a **new** resource created in the Console, and do it in a **new, empty folder**.

### 2. Step 1 – create an instance in the Console and note 4 values

EC2 → **Launch instance**: name `Imported-EC2`, Ubuntu Server 24.04 LTS, `t3.micro`, any key pair (or "Proceed without a key pair"), everything else default.

When it is **Running**, copy from the **Details** and **Tags** tabs:

| Value | Where | Example |
|---|---|---|
| Instance ID | Details → Instance ID | `i-04ab12c34de56f789` |
| AMI ID | Details → AMI ID | `ami-0abc1234def567890` |
| Instance type | Details → Instance type | `t3.micro` |
| Name tag | Tags → Name | `Imported-EC2` |

Or with the CLI:

```bash
aws ec2 describe-instances --region ap-south-1 \
  --filters "Name=tag:Name,Values=Imported-EC2" "Name=instance-state-name,Values=running" \
  --query "Reservations[].Instances[].[InstanceId,ImageId,InstanceType,State.Name]" --output table
```

### 3. Step 2 – `import.tf`

In a new folder with the usual `main.tf` (provider):

```hcl
# 1) Which existing AWS resource to import
import {
  to = aws_instance.imported_ec2
  id = "i-04ab12c34de56f789" # <-- your Instance ID
}

# 2) Code for that resource - must MATCH what exists in AWS
resource "aws_instance" "imported_ec2" {
  ami           = "ami-0abc1234def567890" # <-- your AMI ID (must match exactly)
  instance_type = "t3.micro"

  tags = {
    Name = "Imported-EC2"
  }
}
```

- `to` – the Terraform address; the resource block below uses the same name.
- `id` – the real AWS ID.
- Anything you do not write (subnet, security group, disk, key pair) is read from AWS into the state and **left unchanged**, so these three settings are enough.

### 4. Step 3 – plan

```bash
terraform init
terraform plan
```

```
aws_instance.imported_ec2: Preparing import... [id=i-04ab12c34de56f789]
aws_instance.imported_ec2: Refreshing state... [id=i-04ab12c34de56f789]

Plan: 1 to import, 0 to add, 0 to change, 0 to destroy.
```

`1 to import, 0 to change` means code and AWS match.

| The plan shows | Meaning | Action |
|---|---|---|
| `-/+ must be replaced` with `# forces replacement` next to `ami` | AMI ID does not match | **Do not apply.** Copy the AMI ID again |
| `~ tags` changing or removing `Name` | Tags missing or spelled differently | Write the tags exactly as in AWS |
| `~ instance_type` | Wrong type | Use the type shown in AWS |
| `~ update in-place` only for Terraform-only settings (for example `user_data_replace_on_change`) | Nothing changes in AWS | Safe to apply |
| `1 to import, N to add` | You are in a folder that has other `.tf` files | Use a new, empty folder |

### 5. Step 4 – apply

```bash
terraform apply
```

```
aws_instance.imported_ec2: Importing... [id=i-04ab12c34de56f789]
aws_instance.imported_ec2: Import complete [id=i-04ab12c34de56f789]

Apply complete! Resources: 1 imported, 0 added, 0 changed, 0 destroyed.
```

The server kept running; only the state gained an entry.

### 6. Step 5 – verify

```bash
terraform state list
terraform state show aws_instance.imported_ec2
terraform plan    # "No changes. Your infrastructure matches the configuration."
```

You can now delete the `import {}` block; keep the `resource` block.

**Proof of control:** set `instance_type = "t3.small"` and run `terraform plan` – Terraform plans to change the server. Set it back to `t3.micro`.

### 7. Cleanup

```bash
terraform destroy
```

After import, the server belongs to Terraform: `destroy` **deletes** the instance you created in the Console.

---

## Bonus – `-generate-config-out` (experimental)

Terraform can try to write the resource code for you. Keep **only** the `import` block in `import.tf`, then:

```bash
terraform plan -generate-config-out=generated.tf
```

Terraform warns that config generation is experimental. For EC2 it writes **every** attribute, including ones only AWS can set, so the plan usually fails with about 20 errors:

```
Error: Value for unconfigurable attribute
  Can't configure a value for "arn" / "public_ip" / "private_dns" / "instance_state" ...
Error: Conflicting configuration arguments
  "ipv6_address_count": conflicts with ipv6_addresses
```

Treat `generated.tf` as a **draft** to copy values from:

```bash
grep -E '^\s*(ami|instance_type)\s*=' generated.tf
grep -A3 '^\s*tags\s*=' generated.tf
```

Then replace it with the short resource block from Step 2 and run `terraform plan` again (without `-generate-config-out`; it refuses to overwrite an existing file). For simpler resources (S3 buckets, security groups) the generated code is much cleaner.

## The old way – `terraform import` (CLI)

You will still see this in older projects and interviews:

```bash
# 1. Write the resource block (no import block)
# 2. Import
terraform import aws_instance.imported_ec2 i-04ab12c34de56f789
# 3. Run terraform plan until it shows "No changes"
```

| | `import {}` block (1.5+) | `terraform import` CLI |
|---|---|---|
| Preview in plan | Yes | No – writes straight to the state |
| Config draft | `-generate-config-out` | No |
| Many resources at once | Yes | One command per resource |
| Reviewed in Git | Yes | No |
| Recommended | Yes | Legacy only |

### Import IDs for common resources

| Resource | `to` | `id` |
|---|---|---|
| EC2 instance | `aws_instance.ec2` | `i-04ab12c34de56f789` |
| S3 bucket | `aws_s3_bucket.my_bucket` | `my-existing-bucket` |
| Security group | `aws_security_group.my_sg` | `sg-0987abcd` |
| Key pair | `aws_key_pair.my_key` | `terraform-key` |

Each resource's ID format is in the **Import** section of its page on registry.terraform.io.

---

## Real-world use case

A company built AWS resources by hand and now wants everything in code:

1. List the manual resources and their IDs.
2. Create a Terraform project with the same provider and region.
3. Write an `import {}` block and a matching `resource` block for each one.
4. `terraform plan` – every resource must show "to import" and "0 to change / 0 to destroy".
5. `terraform apply`, then `terraform plan` must say "No changes".
6. From now on, change things only through code.

---

## Common errors

| Error | Cause | Fix |
|---|---|---|
| `Cannot import non-existent remote object` | Instance ID is wrong or the instance was terminated | Check the ID and state with `aws ec2 describe-instances` |
| `Duplicate resource "aws_instance" configuration` | A resource block in `import.tf` and the same one in `generated.tf` | Keep only one |
| `Resource already managed by Terraform` | The address is already in this state | It is already imported; remove the `import` block |
| Plan shows `must be replaced` | AMI (or another fixed setting) does not match | Copy exact values from AWS; never apply a replacing import |
| `Backend configuration changed` | Folder was used with a different backend before | `terraform init -reconfigure` (or `-migrate-state` to keep the state) |

---

## Practice questions

1. What happens on the next apply if `terraform.tfstate` is deleted?
2. What is the difference between `terraform plan -refresh-only` and `terraform apply -refresh-only`?
3. Why should the state file never be committed to Git?
4. Write a `moved` block that renames `aws_s3_bucket.logs` to `aws_s3_bucket.app_logs`.
5. What is the difference between `terraform state rm` and `terraform destroy` for one resource?
6. Why must you never apply an import plan that says "must be replaced"?
7. Why should you not import a resource that another Terraform folder already manages?
8. Give two advantages of the `import {}` block over the `terraform import` command.
9. Homework: create an S3 bucket in the Console, import it, and confirm `terraform plan` shows "No changes".
