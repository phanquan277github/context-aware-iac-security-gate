There are multiple ways to achieve this, here is one solution:

resource "aws_vpc" "example" {
  cidr_block           = "10.0.0.0/16"
  assign_generated_ipv6_cidr_block = true
}
<|im_end|>
