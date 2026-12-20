#!/bin/bash
apt-get update -y
apt-get install -y apache2
systemctl enable --now apache2
echo "<html><h1>Welcome to Terraform Environment & Workspaces</h1></html>" > /var/www/html/index.html
