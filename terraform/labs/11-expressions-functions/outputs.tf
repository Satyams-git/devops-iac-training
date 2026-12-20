output "name_prefix" {
  value = local.name_prefix
}

output "instance_type" {
  value = local.instance_type
}

output "instance_count" {
  value = local.instance_count
}

output "team_emails" {
  value = local.team_emails
}

output "common_tags" {
  value = local.common_tags
}

output "security_group_rules" {
  description = "Ports opened by the dynamic block"
  value       = [for r in aws_security_group.web.ingress : r.from_port]
}

output "web_ports" {
  value = local.web_ports
}
