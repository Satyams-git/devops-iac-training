# ---------- replace_triggered_by ----------
# terraform_data is a built-in resource that just stores a value.
# When app_version changes, the "deployment_id" is replaced too,
# even though it does not reference app_version anywhere.
variable "app_version" {
  type    = string
  default = "1.0.0"
}

resource "terraform_data" "app_version" {
  input = var.app_version
}

resource "random_id" "deployment_id" {
  byte_length = 4

  lifecycle {
    replace_triggered_by = [terraform_data.app_version]
  }
}
