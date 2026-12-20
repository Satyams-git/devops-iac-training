locals {
  # String functions: "Shop App" -> "shop-app"
  name_prefix = "${lower(replace(var.project, " ", "-"))}-${var.environment}"

  # Map lookup with a fallback value
  instance_type = lookup(var.instance_sizes, var.environment, "t3.micro")

  # Conditional expression
  is_prod        = var.environment == "prod"
  instance_count = local.is_prod ? 3 : 1

  # Collection functions: lower-case, remove duplicates, sort
  team = sort(distinct([for m in var.team_members : lower(m)]))

  # for expression that builds a map from a list
  team_emails = { for m in local.team : m => "${m}@example.com" }

  # merge(): combine maps (later maps win)
  common_tags = merge(
    {
      Project     = var.project
      Environment = var.environment
      ManagedBy   = "terraform"
    },
    local.is_prod ? { CostCenter = "production" } : {}
  )

  # Only the web ports (filter with "if")
  web_ports = [for r in var.ingress_rules : r.port if r.port != 22]
}
