# ======================================================================
# Way 1 – classic: random_password + Secrets Manager
# Works everywhere, BUT the password is stored in plain text in terraform.tfstate.
# ======================================================================
resource "random_password" "db_classic" {
  length           = 20
  special          = true
  override_special = "!#%-_=+"
}

resource "aws_secretsmanager_secret" "db_classic" {
  name                    = "training/db-password-classic"
  recovery_window_in_days = 0 # lab only: delete immediately on destroy
}

resource "aws_secretsmanager_secret_version" "db_classic" {
  secret_id     = aws_secretsmanager_secret.db_classic.id
  secret_string = random_password.db_classic.result
}

# ======================================================================
# Way 2 – modern (Terraform 1.11+): ephemeral value + write-only argument
# The password exists only during the run. It is NOT saved in the plan or the state.
# ======================================================================
ephemeral "random_password" "db_modern" {
  length           = 20
  override_special = "!#%-_=+"
}

resource "aws_secretsmanager_secret" "db_modern" {
  name                    = "training/db-password-modern"
  recovery_window_in_days = 0
}

resource "aws_secretsmanager_secret_version" "db_modern" {
  secret_id                = aws_secretsmanager_secret.db_modern.id
  secret_string_wo         = ephemeral.random_password.db_modern.result
  secret_string_wo_version = var.secret_version # Terraform cannot see the old value, so this number tells it when to send a new one
}

# ======================================================================
# SSM Parameter Store (SecureString = encrypted with KMS). Free for standard parameters.
# ======================================================================
resource "aws_ssm_parameter" "api_key" {
  name  = "/training/app/api-key"
  type  = "SecureString"
  value = var.api_key
}

# Reading a secret back with a data source (the value is marked sensitive automatically)
data "aws_ssm_parameter" "api_key" {
  name       = aws_ssm_parameter.api_key.name
  depends_on = [aws_ssm_parameter.api_key]
}
