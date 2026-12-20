#!/bin/bash
# user_data runs as the root user, so sudo is not needed.
apt-get update -y
apt-get install -y apache2
systemctl enable --now apache2

# Create HTML file
echo "<html><h1>We are learning Terraform</h1><p>Served by $(hostname)</p></html>" > /var/www/html/index.html
