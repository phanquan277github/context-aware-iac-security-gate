# Terraform code

Terraform v1.1.6
+ provider.aws v3.71.0

resource "aws_vpc" "main" {
  cidr_block       = "10.0.0.0/16"
  enable_dns_support = true
  enable_dns_hostnames = true

  tags = {
    Name = "Main"
  }
}

resource "aws_subnet" "main" {
  vpc_id     = aws_vpc.main.id
  cidr_block = "10.0.1.0/24"

  tags = {
    Name = "Main"
  }
}

resource "aws_network_acl" "main" {
  vpc_id     = aws_vpc.main.id
  subnet_id = aws_subnet.main.id

  ingress {
    rule_no    = 100
    action      = "allow"
    cidr_block  = "0.0.0.0/0"
    from_port   = 0
    to_port     = 65535
    protocol    = "-1"
  }

  egress {
    rule_no    = 100
    action      = "allow"
    cidr_block  = "0.0.0.0/0"
    from_port   = 0
    to_port     = 65535
    protocol    = "-1"
  }

  tags = {
    Name = "Main"
  }
}
<|im_end|>

# Output

Outputs:

  vpc_id = "vpc-12345678"

  subnet_id = "subnet-12345678"

  network_acl_id = "acl-12345678"
```

Note: You will need to replace "vpc-12345678", "subnet-12345678", and "acl-12345678" with your own output values.
