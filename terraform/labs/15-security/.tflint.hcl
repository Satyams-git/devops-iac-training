# tflint configuration. Run:  tflint --init  &&  tflint
plugin "terraform" {
  enabled = true
  preset  = "recommended"
}

plugin "aws" {
  enabled = true
  version = "0.44.0" # check github.com/terraform-linters/tflint-ruleset-aws/releases for the newest
  source  = "github.com/terraform-linters/tflint-ruleset-aws"
}
