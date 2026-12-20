# Module: web-server

Creates one Ubuntu 24.04 EC2 instance running Apache, plus a security group that allows HTTP.

## Usage

```hcl
module "web" {
  source = "./modules/web-server"

  name          = "shop"
  environment   = "dev"
  instance_type = "t3.micro"
  page_message  = "Welcome to the shop"
}
```

## Inputs

| Name | Type | Default | Description |
|---|---|---|---|
| `name` | string | – (required) | Server name |
| `environment` | string | – (required) | dev / stage / prod |
| `instance_type` | string | `t3.micro` | EC2 type |
| `subnet_id` | string | `null` | Subnet; `null` = default VPC |
| `allowed_http_cidrs` | list(string) | `["0.0.0.0/0"]` | Who can open port 80 |
| `page_message` | string | `Hello from a Terraform module` | Text on the page |
| `tags` | map(string) | `{}` | Extra tags |

## Outputs

| Name | Description |
|---|---|
| `instance_id` | EC2 instance ID |
| `public_ip` | Public IP |
| `url` | `http://<public_ip>` |
| `security_group_id` | Security group ID |
