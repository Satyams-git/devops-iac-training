# One security group, rules generated from var.ingress_rules with a dynamic block.
# Free: security groups cost nothing.
resource "aws_security_group" "web" {
  name        = "${local.name_prefix}-web-sg"
  description = "Web security group built with a dynamic block"

  dynamic "ingress" {
    for_each = var.ingress_rules
    content {
      description = ingress.value.description
      from_port   = ingress.value.port
      to_port     = ingress.value.port
      protocol    = "tcp"
      cidr_blocks = ingress.value.cidr_blocks
    }
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name = "${local.name_prefix}-web-sg"
  }
}
