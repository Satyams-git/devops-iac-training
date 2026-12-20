# Automatically fetches the latest official Ubuntu 24.04 LTS AMI.
# We do not hardcode the AMI ID because AMI IDs become outdated over time.
data "aws_ami" "ubuntu" {
  most_recent = true
  owners      = ["099720109477"] # Canonical (official AWS account of Ubuntu)

  filter {
    name   = "name"
    values = ["ubuntu/images/hvm-ssd-gp3/ubuntu-noble-24.04-amd64-server-*"]
  }

  filter {
    name   = "virtualization-type"
    values = ["hvm"]
  }
}

# Key Pair (for SSH login)
resource "aws_key_pair" "my_key" {
  key_name   = var.key_name
  public_key = file("mykey.pub")
}

# Security Group (virtual firewall)
resource "aws_security_group" "ec2_sg" {
  name        = var.security_group_name
  description = "Allow SSH, HTTP and HTTPS traffic"

  ingress {
    description = "Allow SSH access"
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"] # For the lab only. In a real project use your own IP/32.
  }

  ingress {
    description = "Allow HTTP access"
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  ingress {
    description = "Allow HTTPS access"
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  egress {
    description = "Allow all outbound traffic"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name = "Terraform-EC2-SG"
  }
}

# EC2 Instance with user_data
resource "aws_instance" "my_ec2" {
  ami                    = data.aws_ami.ubuntu.id
  instance_type          = var.instance_type
  key_name               = aws_key_pair.my_key.key_name
  vpc_security_group_ids = [aws_security_group.ec2_sg.id]

  user_data = file("webscript.sh")

  # If the script changes, a new instance is created (otherwise the script does not run again)
  user_data_replace_on_change = true

  tags = {
    Name = "Terraform-WebServer"
  }
}

# Output
output "ec2_public_ip" {
  description = "Public IP of EC2 instance"
  value       = aws_instance.my_ec2.public_ip
}

output "website_url" {
  description = "Open this URL in a browser (after 2-3 minutes)"
  value       = "http://${aws_instance.my_ec2.public_ip}"
}
