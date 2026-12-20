output "app_url" {
  description = "Open this in the browser (after Ansible has run)"
  value       = "http://${aws_lb.web.dns_name}"
}

output "web_servers" {
  value = { for i in aws_instance.web : i.tags["Name"] => {
    id        = i.id
    public_ip = i.public_ip
    az        = i.availability_zone
  } }
}

output "target_group_arn" {
  value = aws_lb_target_group.web.arn
}

output "next_step" {
  value = "cd ../ansible && ansible-playbook site.yml"
}
