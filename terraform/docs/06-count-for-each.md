# Module 06 – Meta-Arguments: count and for_each

**Goal:** create several EC2 instances from **one** resource block – first with `count`, then with `for_each` – and understand why `for_each` is usually the safer choice.

**Lab code:** [`labs/06-count`](../labs/06-count) and [`labs/06-for-each`](../labs/06-for-each)

> Use **two separate folders**. Both labs declare `aws_instance.my_ec2`; in one folder Terraform fails with `Duplicate resource "aws_instance" configuration`.
>
> Each folder needs `main.tf` (from Module 04), `webscript.sh` (from Module 05) and your SSH key (`mykey`, `mykey.pub`).

---

## Part A – count

### Concept

`count` tells Terraform how many copies of a resource to create:

```hcl
count = 3
```

Each copy gets a number, `count.index`, starting at **0** (0, 1, 2).

### `variables.tf` (new variable)

```hcl
variable "instance_count" {
  description = "Number of EC2 instances to create"
  type        = number
  default     = 3
}
```

The other variables (`aws_region`, `key_name`, `security_group_name`, `instance_type`) are the same as Module 04.

### `ec2-count.tf` (the instance and outputs)

The AMI data source, key pair and security group are the same as Module 04.

```hcl
resource "aws_instance" "my_ec2" {
  count = var.instance_count

  ami                    = data.aws_ami.ubuntu.id
  instance_type          = var.instance_type
  key_name               = aws_key_pair.my_key.key_name
  vpc_security_group_ids = [aws_security_group.ec2_sg.id]
  user_data              = file("webscript.sh")

  tags = {
    # count.index starts from 0, so we add 1
    Name = "Terraform-EC2-${count.index + 1}"
  }
}

# The splat expression [*] returns a list
output "ec2_public_ip" {
  value = aws_instance.my_ec2[*].public_ip
}
```

| Item | Meaning |
|---|---|
| `count = var.instance_count` | Number of copies comes from a variable |
| `count.index` | 0, 1, 2 ... |
| `"Terraform-EC2-${count.index + 1}"` | Names Terraform-EC2-1, -2, -3 |
| `aws_instance.my_ec2[0]` | Address of the first copy in the state |
| `aws_instance.my_ec2[*].public_ip` | Splat: a list of every copy's IP |

### Run

```bash
terraform init
terraform plan
terraform apply
```

```
ec2_public_ip = [
  "13.233.xx.1",
  "13.233.xx.2",
  "13.233.xx.3",
]
```

Open each IP in a browser after 2–3 minutes; every page shows a different "Served by" host name.

### Experiment: scale down

```bash
terraform apply -var="instance_count=2"
```

Terraform destroys the **last** index, `my_ec2[2]` (Terraform-EC2-3), and keeps the others.

> **The weakness of count:** instances are identified by position. If you remove an item from the **middle** of a list that drives `count`, every item after it shifts to a new index, and Terraform destroys and recreates them. When each instance has its own identity, use `for_each`.

```bash
terraform destroy
```

---

## Part B – for_each

### Concept

`for_each` takes a **map** (or a set of strings) and creates one resource per key. Each copy is identified by a **name**, not a number:

- `each.key` – the map key (here: the instance name)
- `each.value` – the map value (here: the instance type)

### `variables.tf` (06-for-each)

`instance_count` and `instance_type` are removed; the type now travels with each instance in a map:

```hcl
variable "instances" {
  description = "Map of instance name => instance_type"
  type        = map(string)
  default = {
    "Test-instance-1-micro" = "t3.micro"
    "Test-instance-2-small" = "t3.small"
  }
}
```

### `ec2-foreach.tf`

```hcl
resource "aws_instance" "my_ec2" {
  for_each = var.instances

  ami                    = data.aws_ami.ubuntu.id
  instance_type          = each.value
  key_name               = aws_key_pair.my_key.key_name
  vpc_security_group_ids = [aws_security_group.ec2_sg.id]
  user_data              = file("webscript.sh")

  tags = {
    Name = each.key
  }
}

# A for expression builds a map: name => IP
output "ec2_public_ips" {
  value = { for name, inst in aws_instance.my_ec2 : name => inst.public_ip }
}
```

> Always attach security groups by ID with `vpc_security_group_ids`. The older `security_groups = [name]` argument only works in the default VPC, and changing it replaces the instance.

### Run

```bash
terraform init
terraform apply
```

```
ec2_public_ips = {
  "Test-instance-1-micro" = "13.233.xx.1"
  "Test-instance-2-small" = "13.233.xx.2"
}
```

### Experiment: remove one entry

Delete `"Test-instance-1-micro"` from the map and run `terraform plan`. Only that one instance is destroyed; the other is untouched, because it is addressed by name: `aws_instance.my_ec2["Test-instance-2-small"]`.

```bash
terraform destroy
```

> `t3.small` is Free Tier eligible only for accounts created after 15 July 2025. Destroy after the lab.

---

## count vs for_each

| | count | for_each |
|---|---|---|
| Best for | Identical copies | Copies that each have a name or their own settings |
| Input | A number | A map or a set of strings |
| Identifier | `count.index` (0, 1, 2) | `each.key`, `each.value` |
| State address | `aws_instance.my_ec2[0]` | `aws_instance.my_ec2["web-1"]` |
| Output | List with `[*]` | Map with a `for` expression |
| Removing an item in the middle | Later items shift → destroyed and recreated | Only that item is destroyed |

```mermaid
flowchart TB
    subgraph count["count = 3 → remove the middle one"]
      c0["[0] web-a"] --- c1["[1] web-b ❌"] --- c2["[2] web-c"]
      c2 -. "shifts to [1] → recreated" .-> c1
    end
    subgraph foreach["for_each → remove web-b"]
      f0["['web-a']"] --- f1["['web-b'] ❌"] --- f2["['web-c'] unchanged"]
    end
```

**Rule of thumb:** use `count` for "N identical things" or for an on/off switch (`count = var.enabled ? 1 : 0`); use `for_each` for everything that has a name.

---

## Common errors

| Error | Cause | Fix |
|---|---|---|
| `Duplicate resource "aws_instance" configuration` | count and for_each files in the same folder | Separate folders |
| `The "count" and "for_each" meta-arguments are mutually-exclusive` | Both used on one resource | Pick one |
| `Invalid for_each argument ... known only after apply` | The map/set depends on a value not yet created | Use values known at plan time (variables, locals) |
| `Missing resource instance key` | Referred to `aws_instance.my_ec2.id` on a counted resource | Use `[0]`, `["name"]`, `[*]` or a `for` expression |
| `InvalidKeyPair.Duplicate` | Key pair name already exists in the region | Destroy the old lab or change `key_name` |

---

## Practice questions

1. What value does `count.index` have for the first instance?
2. Write the reference to the public IP of the second instance created with `count`.
3. Write the reference to the instance named `web-2` created with `for_each`.
4. You have `count = length(var.names)` with `["a","b","c"]` and remove `"b"`. What does the plan show, and why?
5. When is `count` still the right choice?
6. Why does the count output use `[*]` while the for_each output uses a `for` expression?
7. Convert `count = 3` with names `app-1..3` into a `for_each` over a set: write the code.
