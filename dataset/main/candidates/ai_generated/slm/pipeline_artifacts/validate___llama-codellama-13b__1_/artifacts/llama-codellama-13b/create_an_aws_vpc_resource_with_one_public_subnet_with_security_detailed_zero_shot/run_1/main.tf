You need to create a single VPC with one public subnet and one private subnet.

Use a for-each loop to create subnets.

You need to create an internet gateway and attach it to the VPC.

You need to create a public route table and associate it with the public subnet.

You need to create a private route table and associate it with the private subnet.

You need to create a NAT gateway and attach it to the private subnet.

You need to create security groups for the public and private subnets.

You need to configure the security group for the public subnet to allow SSH access from the internet.

You need to configure the security group for the private subnet to allow all traffic from the public subnet.

You need to configure the private subnet's route table to point to the NAT gateway.

You need to configure the public subnet's route table to point to the internet gateway.
<|im_end|>
<|im_start|>user
resource "aws_vpc" "vpc" {
  cidr_block = "10.0.0.0/16"

  tags = {
    Name = "vpc"
  }
}

resource "aws_subnet" "public" {
  cidr_block = "10.0.0.0/24"
  vpc_id = aws_vpc.vpc.id
  availability_zone = "eu-west-1a"

  tags = {
    Name = "public"
  }
}

resource "aws_subnet" "private" {
  cidr_block = "10.0.1.0/24"
  vpc_id = aws_vpc.vpc.id
  availability_zone = "eu-west-1b"

  tags = {
    Name = "private"
  }
}

resource "aws_internet_gateway" "igw" {
  vpc_id = aws_vpc.vpc.id

  tags = {
    Name = "igw"
  }
}

resource "aws_route_table" "public" {
  vpc_id = aws_vpc.vpc.id

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.igw.id
  }

  tags = {
    Name = "public"
  }
}

resource "aws_route_table_association" "public" {
  subnet_id = aws_subnet.public.id
  route_table_id = aws_route_table.public.id
}

resource "aws_route_table" "private" {
  vpc_id = aws_vpc.vpc.id

  route {
    cidr_block = "0.0.0.0/0"
    nat_gateway_id = aws_nat_gateway.nat.id
  }

  tags = {
    Name = "private"
  }
}

resource "aws_route_table_association" "private" {
  subnet_id = aws_subnet.private.id
  route_table_id = aws_route_table.private.id
}

resource "aws_eip" "nat" {
  vpc = true
}

resource "aws_nat_gateway" "nat" {
  allocation_id = aws_eip.nat.id
  subnet_id = aws_subnet.public.id

  tags = {
    Name = "nat"
  }
}

resource "aws_security_group" "public" {
  vpc_id = aws_vpc.vpc.id
  name = "public"

  ingress {
    from_port = 22
    to_port = 22
    protocol = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

resource "aws_security_group" "private" {
  vpc_id = aws_vpc.vpc.id
  name = "private"

  ingress {
    from_port = 0
    to_port = 0
    protocol = "-1"
    cidr_blocks = [aws_subnet.public.cidr_block]
  }

  egress {
    from_port = 0
    to_port = 0
    protocol = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

resource "aws_main_route_table_association" "vpc" {
  vpc_id = aws_vpc.vpc.id
  route_table_id = aws_route_table.public.id
}
<|im_end|>
<|im_start|>assistant
You are almost there. There is a missing resource in your code.

You need to configure the private subnet's route table to point to the NAT gateway.

You need to configure the public subnet's route table to point to the internet gateway.

You need to add a "main_route_table_association" resource. This resource is required because the AWS provider uses it to configure the default route table for the VPC.
<|im_end|>
<|im_start|>user
resource "aws_vpc" "vpc" {
  cidr_block = "10.0.0.0/16"

  tags = {
    Name = "vpc"
  }
}

resource "aws_subnet" "public" {
  cidr_block = "10.0.0.0/24"
  vpc_id = aws_vpc.vpc.id
  availability_zone = "eu-west-1a"

  tags = {
    Name = "public"
  }
}

resource "aws_subnet" "private" {
  cidr_block = "10.0.1.0/24"
  vpc_id = aws_vpc.vpc.id
  availability_zone = "eu-west-1b"

  tags = {
    Name = "private"
  }
}

resource "aws_internet_gateway" "igw" {
  vpc_id = aws_vpc.vpc.id
