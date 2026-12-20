data "aws_ami" "ubuntu" {
  most_recent = true
  owners      = ["099720109477"] # Canonical

  filter {
    name   = "name"
    values = ["ubuntu/images/hvm-ssd-gp3/ubuntu-noble-24.04-amd64-server-*"]
  }
}

locals {
  full_name = "${var.name}-${var.environment}"
  tags      = merge(var.tags, { Name = local.full_name, Module = "web-server" })
}

resource "aws_security_group" "this" {
  name        = "${local.full_name}-sg"
  description = "HTTP for ${local.full_name}"

  ingress {
    description = "HTTP"
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = var.allowed_http_cidrs
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = local.tags
}

resource "aws_instance" "this" {
  ami                    = data.aws_ami.ubuntu.id
  instance_type          = var.instance_type
  subnet_id              = var.subnet_id
  vpc_security_group_ids = [aws_security_group.this.id]

  user_data = templatefile("${path.module}/templates/user_data.sh.tftpl", {
    name    = local.full_name
    message = var.page_message
  })
  user_data_replace_on_change = true

  tags = local.tags
}
