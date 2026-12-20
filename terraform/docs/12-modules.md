# Module 12 – Writing Your Own Terraform Modules

**Goal:** package resources into a reusable **module**, call it several times with different inputs, and know when to use a public registry module instead.

**Lab code:** [`labs/12-modules`](../labs/12-modules) – creates **3 × t3.micro** web servers (Free Tier for one instance; destroy right after the lab).

---

## 1. What is a module?

Every folder with `.tf` files is a module.

- **Root module:** the folder where you run `terraform apply`.
- **Child module:** a folder that the root module calls with a `module` block.

You have already used child modules from the registry in Module 10 (`terraform-aws-modules/vpc/aws`). Now you write one.

```mermaid
flowchart LR
    subgraph Root["Root module (labs/12-modules)"]
      B["module &quot;blog&quot;"]
      S1["module &quot;shop&quot; [web1]"]
      S2["module &quot;shop&quot; [web2]"]
    end
    subgraph Child["Child module (modules/web-server)"]
      V[variables.tf<br/>inputs] --> M[main.tf<br/>SG + EC2]
      M --> O[outputs.tf]
    end
    B -- inputs --> V
    S1 -- inputs --> V
    S2 -- inputs --> V
    O -- outputs --> Root
```

**Why modules?**

| Without modules | With modules |
|---|---|
| Copy-paste 50 lines for every server | 6 lines per server |
| A fix must be made in 10 places | Fix once, every caller gets it |
| Every team invents its own naming/tags | Standards are built into the module |

Think of a module as a **function**: variables are the parameters, outputs are the return values, resources are the body.

---

## 2. Module structure

```
12-modules/
├── main.tf               # root: provider + module calls
├── variables.tf
├── outputs.tf
└── modules/
    └── web-server/
        ├── versions.tf   # required providers (no provider block!)
        ├── variables.tf  # inputs
        ├── main.tf       # resources
        ├── outputs.tf    # what callers can use
        ├── templates/user_data.sh.tftpl
        └── README.md     # how to use it
```

Rules for a good module:

1. **No `provider` block inside** – only `required_providers`. The root configures providers and passes them in.
2. **Every input is a variable** with `description` and `type`; sensible `default` for optional ones.
3. **No hard-coded names** – build them from inputs (`"${var.name}-${var.environment}"`), otherwise two calls collide.
4. **Expose outputs** for everything a caller might need (IDs, IPs, URLs).
5. **Use `path.module`** for files inside the module.
6. **Write a README** with inputs and outputs.

---

## 3. The module code

`modules/web-server/variables.tf` (part)

```hcl
variable "name" {
  description = "Name of this web server (used in resource names and tags)"
  type        = string
}

variable "instance_type" {
  description = "EC2 instance type"
  type        = string
  default     = "t3.micro"
}

variable "subnet_id" {
  description = "Subnet to launch in. null = a default subnet of the default VPC"
  type        = string
  default     = null
}
```

`modules/web-server/main.tf` (part)

```hcl
locals {
  full_name = "${var.name}-${var.environment}"
  tags      = merge(var.tags, { Name = local.full_name, Module = "web-server" })
}

resource "aws_security_group" "this" {
  name = "${local.full_name}-sg"
  # ... HTTP ingress from var.allowed_http_cidrs ...
}

resource "aws_instance" "this" {
  ami                    = data.aws_ami.ubuntu.id
  instance_type          = var.instance_type
  subnet_id              = var.subnet_id
  vpc_security_group_ids = [aws_security_group.this.id]

  user_data = templatefile("${path.module}/templates/user_data.sh.tftpl", {
    name    = local.full_name
    message = var.page_message
  })
}
```

A resource named `this` is the convention when a module has one main resource of that type.

`modules/web-server/outputs.tf`

```hcl
output "public_ip" {
  value = aws_instance.this.public_ip
}

output "url" {
  value = "http://${aws_instance.this.public_ip}"
}
```

---

## 4. Calling the module

```hcl
# One call
module "blog" {
  source = "./modules/web-server"

  name         = "blog"
  environment  = var.environment
  page_message = "This is the blog server"
}

# Many calls with for_each (count works too)
module "shop" {
  source   = "./modules/web-server"
  for_each = var.shop_servers

  name          = "shop-${each.key}"
  environment   = var.environment
  instance_type = each.value.instance_type
  page_message  = each.value.message
}
```

Using module outputs:

```hcl
output "blog_url" {
  value = module.blog.url
}

output "shop_urls" {
  value = { for k, m in module.shop : k => m.url }
}
```

Resource addresses now contain the module path: `module.shop["web1"].aws_instance.this`.

---

## 5. Module sources

| Source | Example | Use |
|---|---|---|
| Local path | `source = "./modules/web-server"` | Modules inside the same repo |
| Terraform Registry | `source = "terraform-aws-modules/vpc/aws"` + `version = "~> 6.0"` | Community/official modules |
| Git | `source = "git::https://github.com/org/tf-modules.git//web-server?ref=v1.2.0"` | Company modules in another repo |
| S3 | `source = "s3::https://s3.amazonaws.com/bucket/web-server.zip"` | Private distribution |

- `//web-server` = a sub-folder in the repo; `?ref=v1.2.0` = a Git tag. **Always pin a version or tag** – otherwise a change in the module can change your infrastructure without you changing a line.
- After adding or changing a `source`, run `terraform init` (or `terraform init -upgrade` to get a newer allowed version).
- `version` works only for registry sources.

**Build or reuse?** For standard building blocks (VPC, EKS, RDS, ALB) a well-maintained registry module is usually better than writing your own. Write your own when you need a company standard (naming, tags, security rules) on top – often a small module that *wraps* a registry module.

---

## 6. Hands-on lab

```bash
cd terraform/labs/12-modules
terraform init        # "Initializing modules... - blog in modules/web-server ..."
terraform plan        # Plan: 6 to add (3 SGs + 3 instances)
terraform apply
terraform output
```

Expected:

```
blog_url = "http://13.x.x.x"
shop_urls = {
  "web1" = "http://3.x.x.x"
  "web2" = "http://65.x.x.x"
}
```

Wait 2–3 minutes, open each URL: each page shows its own name (`blog-dev`, `shop-web1-dev`…) and message.

```bash
terraform state list
# module.blog.data.aws_ami.ubuntu
# module.blog.aws_instance.this
# module.blog.aws_security_group.this
# module.shop["web1"].aws_instance.this
# ...
```

### Experiments

1. **Add a server:** add `web3 = { instance_type = "t3.micro", message = "Shop server 3" }` to `shop_servers` → plan: 2 to add, nothing else changes.
2. **Change the module once:** in `modules/web-server/main.tf` add a tag `Backup = "daily"` to `local.tags` → plan shows **every** server updated in place.
3. **Forget a required input:** remove `environment` from `module "blog"` → `Missing required argument: The argument "environment" is required`.

### Cleanup

```bash
terraform destroy
```

---

## 7. Common errors

| Error | Cause | Fix |
|---|---|---|
| `Module not installed` | New/changed `module` block | `terraform init` |
| `Unsupported argument "x"` in a module block | The module has no `variable "x"` | Add the variable to the module, or fix the name |
| `Missing required argument` | A variable without default was not passed | Pass it in the module block |
| `Unsupported attribute "x"` on `module.y.x` | The module has no `output "x"` | Add the output |
| `InvalidGroup.Duplicate` | Two calls produce the same SG name | Build names from inputs (`name`, `environment`) |
| `Provider configuration not present` after removing a module | Old resources in state need the provider | Keep the provider block until `destroy`/`apply` removed them |
| `no file exists at templates/...` | Path relative to where you run Terraform | Use `${path.module}/templates/...` |

---

## Practice questions

1. What is the difference between the root module and a child module?
2. Why must a reusable module not contain a `provider` block?
3. A module is like a function. What are its parameters and return values?
4. How do you call the same module 3 times with different settings?
5. How do you read the public IP of `module.shop["web2"]` in the root module?
6. Why should you pin `version` or `?ref=` for a module source?
7. When would you write your own module instead of using a registry module?
8. What must you run after adding a new `module` block?
9. Why are resources inside modules often named `this`?
10. What happens to all callers when you change a resource inside a local module?
