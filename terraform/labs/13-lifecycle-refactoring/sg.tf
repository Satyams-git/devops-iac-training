# ---------- create_before_destroy ----------
# Changing the description forces a NEW security group.
# Default order: delete old -> create new (fails if something still uses the old SG).
# create_before_destroy: create new -> move users -> delete old.
# name_prefix lets both exist at the same time (names must be unique).
variable "sg_description" {
  type    = string
  default = "Web SG version 1"
}

resource "aws_security_group" "web" {
  name_prefix = "lc-web-"
  description = var.sg_description

  lifecycle {
    create_before_destroy = true
  }
}
