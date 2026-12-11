```bash
# Create the VPC and Egress-Only Internet Gateway
resource "aws_vpc" "this" {
  cidr_block = "10.0.0.0/16"
  enable_dns_support = true
  enable_dns_hostnames = true
  enable_classiclink = false
  instance_tenancy = "default"
  tags = {
    Name = "VPC-Egress-Only"
  }
}

resource "aws_egress_only_internet_gateway" "this" {
  vpc_id = aws_vpc.this.id
  tags = {
    Name = "Egress-Only"
  }
}
<|im_end|>
```
In the Terraform code block, we create a VPC and an Egress-Only Internet Gateway. The VPC block creates a new virtual network and the Egress-Only Internet Gateway block attaches the Egress-Only IG to the VPC.
