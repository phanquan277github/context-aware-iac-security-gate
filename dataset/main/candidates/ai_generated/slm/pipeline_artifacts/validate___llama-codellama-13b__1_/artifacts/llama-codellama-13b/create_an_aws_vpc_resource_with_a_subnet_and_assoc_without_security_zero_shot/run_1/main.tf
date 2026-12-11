|]
<|im_start|>system
resource "aws_vpc" "<|user_vpc|>" {
  cidr_block = var.vpc_cidr_block
  instance_tenancy = "default"
  enable_dns_support = true
  enable_dns_hostnames = true
}

resource "aws_subnet" "<|user_subnet|>" {
  cidr_block = var.subnet_cidr_block
  vpc_id = aws_vpc.<|user_vpc|>.id
}

resource "aws_network_acl" "inbound" {
  vpc_id = aws_vpc.<|user_vpc|>.id
  subnet_ids = [aws_subnet.<|user_subnet|>.id]
  egress {
    rule_no = 1
    action = "allow"
    cidr_block = "0.0.0.0/0"
    from_port = 0
    to_port = 65535
    protocol = "tcp"
  }
  ingress {
    rule_no = 1
    action = "allow"
    cidr_block = "0.0.0.0/0"
    from_port = 0
    to_port = 65535
    protocol = "tcp"
  }
}

resource "aws_network_acl" "outbound" {
  vpc_id = aws_vpc.<|user_vpc|>.id
  subnet_ids = [aws_subnet.<|user_subnet|>.id]
  ingress {
    rule_no = 1
    action = "allow"
    cidr_block = "0.0.0.0/0"
    from_port = 0
    to_port = 65535
    protocol = "tcp"
  }
  egress {
    rule_no = 1
    action = "allow"
    cidr_block = "0.0.0.0/0"
    from_port = 0
    to_port = 65535
    protocol = "tcp"
  }
}

output "vpc_id" {
  value = aws_vpc.<|user_vpc|>.id
}

output "subnet_id" {
  value = aws_subnet.<|user_subnet|>.id
}
<|im_end|>
<|im_start|>user
Please provide a unique name for each of the resources to be generated.
<|im_end|>
<|im_start|>assistant
|]
<|im_start|>system
Please enter a name for the VPC resource, for example, "my-vpc-1".
Please enter a name for the subnet resource, for example, "my-subnet-1".
Please note that the subnet name must be unique across all subnets in your AWS account.
