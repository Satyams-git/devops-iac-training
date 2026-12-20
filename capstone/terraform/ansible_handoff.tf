# Terraform -> Ansible handoff:
# 1. a static inventory with the web servers
# 2. group_vars with values Ansible needs (target group ARN, ALB DNS name, SSH key)
# Both files are generated – they are in .gitignore.

resource "local_file" "ansible_inventory" {
  filename        = "${path.module}/../ansible/inventory/hosts.ini"
  file_permission = "0644"
  content = templatefile("${path.module}/templates/hosts.ini.tftpl", {
    servers = [for i in aws_instance.web : {
      name        = i.tags["Name"]
      public_ip   = i.public_ip
      instance_id = i.id
    }]
  })
}

resource "local_file" "ansible_group_vars" {
  filename        = "${path.module}/../ansible/group_vars/all/terraform.yml"
  file_permission = "0644"
  content = templatefile("${path.module}/templates/terraform_vars.yml.tftpl", {
    region           = var.region
    alb_dns_name     = aws_lb.web.dns_name
    target_group_arn = aws_lb_target_group.web.arn
    private_key_path = var.private_key_path
  })
}
