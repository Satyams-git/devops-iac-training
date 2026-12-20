resource "aws_security_group" "app" {
  name   = "app-sg"
  vpc_id = local.vpc_id

  ingress {
    description = "HTTP"
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

resource "aws_instance" "app" {
  ami                    = data.aws_ami.ubuntu.id
  instance_type          = "t3.micro"
  subnet_id              = local.subnet_ids[0]
  vpc_security_group_ids = [aws_security_group.app.id]

  user_data = <<-EOT
    #!/bin/bash
    apt-get update -y && apt-get install -y nginx
    echo "<h1>App in the shared VPC</h1><p>$(hostname)</p>" > /var/www/html/index.html
  EOT

  tags = {
    Name = "app-server"
  }
}

# Uses the ALIASED provider -> created in us-east-1.
# The account ID from a data source makes the name unique.
resource "aws_s3_bucket" "backup" {
  provider      = aws.virginia
  bucket        = "app-backup-${data.aws_caller_identity.current.account_id}-use1"
  force_destroy = true
}
