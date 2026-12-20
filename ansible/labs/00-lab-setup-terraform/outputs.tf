output "public_ips" {
  description = "For the browser and SSH from your laptop"
  value       = { for name, inst in aws_instance.lab : name => inst.public_ip }
}

output "private_ips" {
  description = "For the Ansible inventory"
  value       = { for name, inst in aws_instance.lab : name => inst.private_ip }
}

output "master_ssh_command" {
  description = "Log in to the master (run from the folder that contains your private key)"
  value       = "ssh -i ansible-key ubuntu@${aws_instance.lab["Ansible-Master"].public_ip}"
}
