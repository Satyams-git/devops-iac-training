# Import an EC2 instance that was created manually in the AWS Console.
#
# Before you start (copy these 4 values from Console -> EC2 -> Instance -> Details):
#   Instance ID, AMI ID, Instance type, Name tag
#
# Steps:
#   1. Replace the 4 placeholder values below with your own values.
#   2. terraform init
#   3. terraform plan    -> expected: "Plan: 1 to import, 0 to add, 0 to change, 0 to destroy."
#                           If you see "must be replaced", the AMI ID does not match - do NOT apply.
#   4. terraform apply   -> the instance is added to the state (the server is not touched).
#   5. terraform plan    -> expected: "No changes."
#   6. After the import, you can delete the import block. Keep the resource block.

# 1) Which existing AWS resource to import
import {
  to = aws_instance.imported_ec2
  id = "i-0123456789abcdef0" # <-- your Instance ID
}

# 2) Code for that resource - it must MATCH what exists in AWS
resource "aws_instance" "imported_ec2" {
  ami           = "ami-0123456789abcdef0" # <-- your AMI ID (must match exactly)
  instance_type = "t3.micro"              # <-- your instance type

  tags = {
    Name = "Imported-EC2" # <-- your Name tag
  }
}
