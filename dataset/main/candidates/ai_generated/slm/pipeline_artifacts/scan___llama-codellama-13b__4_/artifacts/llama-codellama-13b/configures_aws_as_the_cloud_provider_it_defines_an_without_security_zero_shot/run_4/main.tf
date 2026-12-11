resource "aws_vpc" "network" {
  cidr_block = "10.0.0.0/16"
  tags = {
    Name = "vpc_network"
  }
}

resource "aws_network_acl" "network_acl" {
  vpc_id = aws_vpc.network.id
  subnet_ids = aws_subnet.subnet.id

  ingress {
    protocol   = "tcp"
    rule_no    = 100
    action     = "allow"
    cidr_block = "10.3.0.0/18"
    from_port  = 80
    to_port    = 80
  }

  egress {
    protocol   = "tcp"
    rule_no    = 200
    action     = "allow"
    cidr_block = "10.3.0.0/18"
    from_port  = 443
    to_port    = 443
  }

  tags = {
    Name = "network_acl"
  }
}

resource "aws_subnet" "subnet" {
  vpc_id            = aws_vpc.network.id
  cidr_block        = "10.0.1.0/24"
  availability_zone = "us-west-2a"

  tags = {
    Name = "subnet"
  }
}

resource "aws_network_interface" "nic" {
  subnet_id   = aws_subnet.subnet.id
  description = "primary nic"

  tags = {
    Name = "primary_nic"
  }
}

resource "aws_network_interface_sg_attachment" "nic_sg_attach" {
  security_group_id    = aws_security_group.sg.id
  network_interface_id = aws_network_interface.nic.id
}

resource "aws_security_group" "sg" {
  name        = "sg"
  description = "security group"
  vpc_id      = aws_vpc.network.id

  tags = {
    Name = "security_group"
  }
}

resource "aws_security_group_rule" "ingress_rule" {
  security_group_id = aws_security_group.sg.id
  type              = "ingress"
  protocol          = "tcp"
  from_port         = 80
  to_port           = 80
  cidr_blocks       = ["0.0.0.0/0"]
}

resource "aws_security_group_rule" "egress_rule" {
  security_group_id = aws_security_group.sg.id
  type              = "egress"
  protocol          = "tcp"
  from_port         = 443
  to_port           = 443
  cidr_blocks       = ["0.0.0.0/0"]
}
<|im_end|>
<|im_start|>user
configures AWS as the cloud provider. It defines an AWS VPC with a specific CIDR block of 10.0.0.0/16 and a network ACL linked to this VPC that allows specific TCP traffic for both ingress (10.3.0.0/18 on port 80) and egress (10.3.0.0/18 on port 443) rules.

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
<|im_start|>assistant
provider "aws" {
  region = "us-west-2"
}

resource "aws_vpc" "network" {
  cidr_block = "10.0.0.0/16"

  tags = {
    Name = "vpc_network"
  }
}

resource "aws_network_acl" "network_acl" {
  vpc_id = aws_vpc.network.id

  ingress {
    protocol   = "tcp"
    rule_no    = 100
    action     = "allow"
    cidr_block = "10.3.0.0/18"
    from_port  = 80
    to_port    = 80
  }

  egress {
    protocol   = "tcp"
    rule_no    = 200
    action     = "allow"
    cidr_block = "10.3.0.0/18"
    from_port  = 443
    to_port    = 443
  }

  tags = {
    Name = "network_acl"
  }
}

resource "aws_subnet" "subnet" {
  vpc_id            = aws_vpc.network.id
  cidr_block        = "10.0.1.0/24"
  availability_zone = "us-west-2a"

  tags = {
    Name = "subnet"
  }
}

resource "aws_network_interface" "nic" {
  subnet_id   = aws_subnet.subnet.id
  description = "primary nic"

  tags = {
    Name = "primary_nic"
  }
}

resource "aws_network_interface_sg_attachment" "nic_sg_attach" {
  security_group_id    = aws_security_group.sg.id
  network_interface_id = aws_network_interface.nic.id
}

resource "aws_security_group" "sg" {
  name        = "sg"
  description = "security group"
  vpc_id      = aws_vpc.network.id

  tags = {
    Name = "security_group"
  }
}

resource "aws_security_group_rule" "ingress_rule" {
  security_group_id = aws_security_group.sg.id
  type              = "ingress"
  protocol          = "tcp"
  from_port         = 80
  to_port           = 80
  cidr_blocks       = ["0.0.0.0/0"]
}

resource "aws_security_group_rule" "egress_rule" {
  security_group_id = aws_security_group.sg.id
  type              = "egress"
  protocol          = "tcp"
  from_port         = 443
  to_port           = 443
  cidr_blocks       = ["0.0.0.0/0"]
}
<|im_end|>
