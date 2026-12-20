#!/bin/bash
# The AMI is Ubuntu, so we use apt. (Amazon Linux uses dnf/yum)
apt-get update -y
apt-get install -y nginx
systemctl enable --now nginx
echo "<html><h1>We are learning Terraform</h1><p>Served by $(hostname)</p></html>" > /var/www/html/index.html
