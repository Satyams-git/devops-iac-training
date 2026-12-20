# Module 11 – Expressions, Functions, dynamic Blocks and templatefile

**Goal:** write less, smarter Terraform code: compute values with **locals**, **functions** and **for expressions**, generate repeated nested blocks with **dynamic**, and render scripts and config files with **templatefile()**.

**Lab code:** [`labs/11-expressions-functions`](../labs/11-expressions-functions) – creates only **one security group** (free) and two local files.

---

## 1. locals – named values computed once

```hcl
locals {
  name_prefix = "${lower(replace(var.project, " ", "-"))}-${var.environment}"   # "shop-app-dev"
}

resource "aws_security_group" "web" {
  name = "${local.name_prefix}-web-sg"
}
```

| | `variable` | `local` |
|---|---|---|
| Who sets it | The user (tfvars, `-var`, env) | The code itself |
| Can be an expression | No (only a default value) | Yes – functions, other locals, resources |
| Use it for | Inputs that change per run/environment | Values derived from inputs; repeated text; naming rules |

Rule of thumb: if you copy the same expression twice, make it a local.

---

## 2. Expressions you will use every day

| Expression | Example | Result |
|---|---|---|
| Interpolation | `"${var.name}-${var.env}"` | `web-dev` |
| Conditional | `var.env == "prod" ? 3 : 1` | `3` or `1` |
| Map lookup | `var.instance_sizes["stage"]` | `t3.small` |
| Splat | `aws_instance.web[*].public_ip` | list of IPs |
| for → list | `[for s in var.names : upper(s)]` | `["A","B"]` |
| for → map | `{ for s in var.names : s => length(s) }` | `{a=1,b=1}` |
| for with filter | `[for r in var.rules : r.port if r.port != 22]` | ports except 22 |

```mermaid
flowchart LR
    V[variables<br/>inputs] --> L[locals<br/>functions + for + conditionals]
    L --> R[resources]
    L --> T[templatefile<br/>scripts / configs]
    R --> O[outputs]
```

---

## 3. Built-in functions

You cannot write your own functions in HCL – you combine the built-in ones. Try any of them in **`terraform console`**:

```bash
cd terraform/labs/11-expressions-functions
terraform init
terraform console
> upper("devops")
"DEVOPS"
> cidrsubnet("10.0.0.0/16", 8, 1)
"10.0.1.0/24"
> exit
```

| Group | Functions | Example → result |
|---|---|---|
| String | `lower`, `upper`, `title`, `replace`, `split`, `join`, `format`, `trimspace`, `substr` | `join("-", ["a","b"])` → `"a-b"` |
| Collection | `length`, `contains`, `concat`, `distinct`, `sort`, `flatten`, `keys`, `values`, `merge`, `lookup`, `zipmap`, `element`, `slice` | `merge({a=1},{b=2})` → `{a=1,b=2}` |
| Numeric | `min`, `max`, `ceil`, `floor` | `max(2, 5)` → `5` |
| Encoding | `jsonencode`, `jsondecode`, `yamlencode`, `base64encode` | `jsonencode({a=1})` → `"{\"a\":1}"` |
| Filesystem | `file`, `templatefile`, `fileexists`, `filebase64` | `file("mykey.pub")` |
| Network | `cidrsubnet`, `cidrhost`, `cidrnetmask` | `cidrhost("10.0.1.0/24", 10)` → `"10.0.1.10"` |
| Type | `tostring`, `tonumber`, `tolist`, `toset`, `tomap`, `try`, `can` | `try(var.x.y, "default")` |
| Date | `timestamp`, `formatdate` | ⚠ `timestamp()` changes every run → endless diffs |

`try()` and `can()` are useful with optional data: `try(local.settings.port, 80)` returns 80 when `port` is missing.

---

## 4. dynamic blocks – repeat a nested block

A security group with 5 ports needs 5 `ingress { }` blocks. With **dynamic**, one block generates them from a list:

```hcl
variable "ingress_rules" {
  type = list(object({
    port        = number
    description = string
    cidr_blocks = list(string)
  }))
}

resource "aws_security_group" "web" {
  name = "${local.name_prefix}-web-sg"

  dynamic "ingress" {               # the NAME of the nested block to generate
    for_each = var.ingress_rules
    content {
      description = ingress.value.description   # iterator = block name
      from_port   = ingress.value.port
      to_port     = ingress.value.port
      protocol    = "tcp"
      cidr_blocks = ingress.value.cidr_blocks
    }
  }
}
```

- `ingress.value` = the current element, `ingress.key` = its index or map key.
- `dynamic` works for **nested blocks** (`ingress`, `setting`, `filter`, `ebs_block_device`…), not for whole resources – use `count`/`for_each` for those.
- Don't overuse it: a reader must run the loop in their head. For 2 fixed rules, write 2 plain blocks.

---

## 5. templatefile() – render scripts and configs

Instead of a fixed `webscript.sh`, keep a **template** with placeholders and loops:

`templates/userdata.sh.tftpl`

```bash
#!/bin/bash
# Rendered by Terraform for environment: ${environment}
apt-get update -y
%{ for p in packages ~}
apt-get install -y ${p}
%{ endfor ~}
%{ if environment == "prod" ~}
echo "Production server - extra monitoring enabled"
%{ else ~}
echo "Non-production server"
%{ endif ~}
```

Use it:

```hcl
user_data = templatefile("${path.module}/templates/userdata.sh.tftpl", {
  environment = var.environment
  packages    = ["nginx", "curl", "git"]
})
```

| Template syntax | Meaning |
|---|---|
| `${expr}` | Insert a value (functions allowed: `${upper(env)}`) |
| `%{ for x in list } … %{ endfor }` | Loop |
| `%{ if cond } … %{ else } … %{ endif }` | Condition |
| `~` | Strip the newline/spaces next to the directive (cleaner output) |
| `$${x}` | A literal `${x}` (needed for bash variables like `$${HOME}`) |

`$(hostname)` and `$HOME` need no escaping – only `${` is special.

`path.module` = the folder of the current module. Always use it in paths so the code works when called as a module.

---

## 6. Hands-on lab

```bash
cd terraform/labs/11-expressions-functions
terraform init
terraform plan
```

**Read the plan before applying:**

- The security group name is `shop-app-dev-web-sg` (from `project = "Shop App"`).
- It has 3 ingress rules – generated from one `dynamic` block.
- Two `local_file` resources will write into `rendered/`.

```bash
terraform apply
terraform output
cat rendered/user-data.sh
cat rendered/index.html
```

Expected outputs (shortened):

```
common_tags = {
  "Environment" = "dev"
  "ManagedBy"   = "terraform"
  "Project"     = "Shop App"
}
instance_count = 1
instance_type  = "t3.micro"
name_prefix    = "shop-app-dev"
team_emails = {
  "asha"  = "asha@example.com"
  "meena" = "meena@example.com"
  "ravi"  = "ravi@example.com"
}
web_ports = [80, 443]
```

Note: `team_members` had `"Meena"` and `"ravi"` twice → `lower` + `distinct` + `sort` cleaned it up.

### Experiments

1. **Switch to prod:**
   ```bash
   terraform plan -var="environment=prod"
   ```
   The plan shows a new tag `CostCenter = "production"`, the rendered script contains the prod line, and the SG is **replaced** (its name changes).
2. **Add a rule:** add `{ port = 8080, description = "App", cidr_blocks = ["10.0.0.0/16"] }` to `ingress_rules` in `variables.tf` → plan shows the SG updated **in place**.
3. **Break validation:** `terraform plan -var="environment=qa"` → `environment must be dev, stage or prod.`
4. Open `terraform console` and try `local.web_ports`, `local.team`, `cidrsubnet("10.0.0.0/16", 4, 2)`.

`default_tags` in the provider block puts `common_tags` on every AWS resource automatically – check the SG's tags in the Console.

### Cleanup

```bash
terraform destroy
```

---

## 7. Common errors

| Error | Cause | Fix |
|---|---|---|
| `Invalid template interpolation value: Cannot include the given value in a string template: string required` | Inserting a list/map with `${}` | Use `join(", ", list)` or a `%{ for }` loop |
| `Invalid function argument` | Wrong type (e.g. number to `upper`) | Convert: `tostring()`; check the function docs |
| `Unsupported attribute` on `ingress.value.x` | Field missing in the object type | Add it to the variable `type`, or use `try()` |
| `Call to function "templatefile" failed: vars map does not contain key "x"` | Template uses a variable you did not pass | Add it to the map |
| Bash variable `${HOME}` breaks the template | `${` is Terraform syntax | Write `$${HOME}` |
| Plan changes every run | `timestamp()` or `uuid()` in a resource | Use `terraform_data` / `random_*` resources, or `ignore_changes` |

---

## Practice questions

1. When do you use a `local` instead of a `variable`?
2. Write a for expression that turns `["web","db"]` into `{ web = "web-dev", db = "db-dev" }`.
3. What do `distinct()`, `merge()` and `lookup()` do?
4. What is `cidrsubnet("10.0.0.0/16", 8, 3)`?
5. Why is a `dynamic` block not allowed to create whole resources?
6. Inside `dynamic "ingress"`, what are `ingress.key` and `ingress.value`?
7. What does `~` do in `%{ for p in packages ~}`?
8. How do you write a literal `${USER}` in a template file?
9. Why should `path.module` be used in `templatefile()` paths?
10. What is `default_tags` and why is it better than repeating tags on every resource?
