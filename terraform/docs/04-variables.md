# Module 04 – Variables, tfvars and Precedence

**Goal:** remove hard-coded values so the same code works for different regions, sizes and environments.

**Lab code:** [`labs/04-variables`](../labs/04-variables) – this is the Module 03 EC2 + SSH code, with the fixed values turned into variables.

---

## 1. Why variables?

Hard-coded values (`"ap-south-1"`, `"t3.micro"`) mean you must edit the code every time something changes. With variables you declare an input once and supply its value from outside: a `terraform.tfvars` file, a `-var` flag, or an environment variable.

```mermaid
flowchart LR
    D[default in variables.tf] --> V((var.instance_type))
    E[TF_VAR_instance_type] --> V
    T[terraform.tfvars] --> V
    A[*.auto.tfvars] --> V
    C["-var / -var-file"] --> V
    V --> R[aws_instance.my_ec2]
```

---

## 2. Step 1 – `variables.tf`

```hcl
variable "aws_region" {
  description = "AWS region where resources will be created"
  type        = string
  default     = "ap-south-1"
}

variable "key_name" {
  description = "Key pair name for EC2 login"
  type        = string
  default     = "terraform-key"
}

variable "security_group_name" {
  description = "Name of the security group"
  type        = string
  default     = "terraform-ec2-sg"
}

variable "instance_type" {
  description = "EC2 instance type (t3.micro is free tier eligible)"
  type        = string
  default     = "t3.micro"
}
```

> There is no variable for the AMI ID: the `data "aws_ami"` block from Module 03 already finds the latest Ubuntu AMI in whichever region you use.

## 3. Step 2 – use the variables

`main.tf`:

```hcl
provider "aws" {
  region = var.aws_region
}
```

`ec2.tf` (changed lines only – the rest is the Module 03 file):

```hcl
resource "aws_key_pair" "my_key" {
  key_name   = var.key_name
  public_key = file("mykey.pub")
}

resource "aws_security_group" "ec2_sg" {
  name = var.security_group_name
  # ... ingress / egress rules as in Module 03
}

resource "aws_instance" "my_ec2" {
  ami                    = data.aws_ami.ubuntu.id
  instance_type          = var.instance_type
  key_name               = aws_key_pair.my_key.key_name
  vpc_security_group_ids = [aws_security_group.ec2_sg.id]
}
```

You refer to a variable as `var.<name>`. The SSH key files `mykey` and `mykey.pub` must be in the same folder (`ssh-keygen -t ed25519 -f mykey -N ""`).

## 4. Step 3 – override defaults with `terraform.tfvars`

```hcl
# These values override the defaults in variables.tf
aws_region          = "ap-south-1"
instance_type       = "t3.small"
key_name            = "terraform-key"
security_group_name = "training-ec2-sg"
```

Terraform loads `terraform.tfvars` and any `*.auto.tfvars` file **automatically**.

## 5. Step 4 – run it

```bash
terraform init
terraform plan
terraform apply
```

In the plan, `instance_type` is now `t3.small` and the security group is `training-ec2-sg` – both came from `terraform.tfvars`.

Other ways to pass values:

```bash
terraform plan -var="instance_type=t3.micro"      # one value on the command line
terraform plan -var-file="dev.tfvars"              # a specific file (used in Module 09)
export TF_VAR_instance_type=t3.micro               # environment variable
```

---

## 6. Precedence: which value wins?

When the same variable gets a value from several places, the **later** source in this list wins:

| Order | Source | Example |
|---|---|---|
| 1 (lowest) | `default` in `variables.tf` | `default = "t3.micro"` |
| 2 | Environment variable | `TF_VAR_instance_type=t3.small` |
| 3 | `terraform.tfvars` | `instance_type = "t3.small"` |
| 4 | `*.auto.tfvars` (alphabetical order) | `dev.auto.tfvars` |
| 5 (highest) | `-var` and `-var-file` on the command line (in the order given) | `-var="instance_type=t3.medium"` |

If a variable has no default and no value is supplied, Terraform asks for it interactively.

---

## 7. More variable features

| Feature | What it does |
|---|---|
| `type` | `string`, `number`, `bool`, `list(...)`, `map(...)`, `object({...})` |
| `default` | Value used when nothing else sets the variable |
| `description` | Documents the variable |
| `sensitive = true` | Hides the value in plan and output (passwords, tokens) |
| `nullable = false` | Rejects `null` as a value |
| `validation {}` | Rejects values that break a rule |

**Validation example**

```hcl
variable "instance_type" {
  type    = string
  default = "t3.micro"

  validation {
    condition     = contains(["t3.micro", "t3.small"], var.instance_type)
    error_message = "Only t3.micro or t3.small are allowed in training."
  }
}
```

```bash
terraform plan -var="instance_type=m5.large"
# Error: Invalid value for variable ... Only t3.micro or t3.small are allowed in training.
```

---

## 8. Benefits

1. The same code serves dev, test and prod with different values.
2. One codebase can deploy to several regions.
3. Settings live in one place, which makes reviews easier.
4. Validation catches mistakes before anything is created.

## Cleanup

```bash
terraform destroy
```

---

## Common errors

| Error | Cause | Fix |
|---|---|---|
| `Reference to undeclared input variable` | Used `var.x` without a `variable "x"` block | Declare it in `variables.tf` |
| `Value for undeclared variable` (warning) | A tfvars file sets a variable that is not declared | Remove it or declare it |
| `Invalid value for variable` | A `validation` rule failed | Pass an allowed value |
| `Unsupported argument` in a variable block | Typo, for example `descripton` | Fix the spelling |
| Smart quotes in a description (`“ ”`) | Copied from a document | Use plain `"` quotes |

---

## Practice questions

1. Which file does Terraform load automatically, and which ones must be passed with `-var-file`?
2. `default = "t3.micro"`, `terraform.tfvars` says `t3.small`, and you run `terraform plan -var="instance_type=t3.medium"`. Which value is used, and why?
3. Why is there no variable for the AMI ID in this lab?
4. When would you set `sensitive = true`? Does it encrypt the value in the state file?
5. Write a variable `environment` that only accepts `dev`, `stage` or `prod`.
6. What happens when a variable has no default and you do not pass a value?
