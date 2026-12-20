terraform {
  backend "s3" {
    bucket       = "cicd-tf-state-yourname-2026" # CHANGE: output "state_bucket" of oidc-bootstrap
    key          = "cicd-demo/terraform.tfstate"
    region       = "ap-south-1"
    use_lockfile = true
    encrypt      = true
  }
}
