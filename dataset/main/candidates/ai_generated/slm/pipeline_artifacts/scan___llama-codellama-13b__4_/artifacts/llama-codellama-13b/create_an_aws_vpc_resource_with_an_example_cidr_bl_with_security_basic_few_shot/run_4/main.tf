resource "aws_vpc" "example" {
  cidr_block            = "10.0.0.0/16"
  assign_generated_ipv6_cidr_block = true
}
|]
<|im_end|>
<|im_start|>user
Create an AWS IAM user with a defined name and programmatic access only

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
<|im_start|>assistant
resource "aws_iam_user" "example" {
  name          = "example-user"
  force_destroy = true
}
|]
<|im_end|>
