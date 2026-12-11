provider "aws" {
  region = "us-east-1"
}

resource "aws_vpc" "mysql_pg_vpc" {
  cidr_block = "10.0.0.0/16"
  instance_tenancy = "default"
}

resource "aws_subnet" "mysql_pg_subnet_az1" {
  cidr_block = "10.0.0.0/24"
  vpc_id = aws_vpc.mysql_pg_vpc.id
  availability_zone = "us-east-1a"
}

resource "aws_subnet" "mysql_pg_subnet_az2" {
  cidr_block = "10.0.1.0/24"
  vpc_id = aws_vpc.mysql_pg_vpc.id
  availability_zone = "us-east-1b"
}

resource "aws_internet_gateway" "mysql_pg_igw" {
  vpc_id = aws_vpc.mysql_pg_vpc.id
}

resource "aws_route_table" "mysql_pg_rt" {
  vpc_id = aws_vpc.mysql_pg_vpc.id

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.mysql_pg_igw.id
  }
}

resource "aws_route_table_association" "mysql_pg_rta_az1" {
  subnet_id = aws_subnet.mysql_pg_subnet_az1.id
  route_table_id = aws_route_table.mysql_pg_rt.id
}

resource "aws_route_table_association" "mysql_pg_rta_az2" {
  subnet_id = aws_subnet.mysql_pg_subnet_az2.id
  route_table_id = aws_route_table.mysql_pg_rt.id
}

resource "aws_security_group" "mysql_pg_sg" {
  name = "mysql_pg_sg"
  vpc_id = aws_vpc.mysql_pg_vpc.id

  ingress {
    from_port = 3306
    to_port = 3306
    protocol = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  ingress {
    from_port = 5432
    to_port = 5432
    protocol = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

resource "aws_db_subnet_group" "mysql_pg_dbsg" {
  name = "mysql_pg_dbsg"
  subnet_ids = [aws_subnet.mysql_pg_subnet_az1.id, aws_subnet.mysql_pg_subnet_az2.id]
}
<|im_end|>
<|im_start|>user
Create a VPC with two subnets in different availability zones, a route table for internet access, a security group with inbound rules for MySQL and PostgreSQL traffic, and a database subnet group that includes both subnets.

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
<|im_start|>assistant

provider "aws" {
  region = "us-east-1"
}

resource "aws_vpc" "mysql_pg_vpc" {
  cidr_block = "10.0.0.0/16"
  instance_tenancy = "default"
}

resource "aws_subnet" "mysql_pg_subnet_az1" {
  cidr_block = "10.0.0.0/24"
  vpc_id = aws_vpc.mysql_pg_vpc.id
  availability_zone = "us-east-1a"
}

resource "aws_subnet" "mysql_pg_subnet_az2" {
  cidr_block = "10.0.1.0/24"
  vpc_id = aws_vpc.mysql_pg_vpc.id
  availability_zone = "us-east-1b"
}

resource "aws_route_table" "mysql_pg_rt" {
  vpc_id = aws_vpc.mysql_pg_vpc.id

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.mysql_pg_igw.id
  }
}

resource "aws_route_table_association" "mysql_pg_rta_az1" {
  subnet_id = aws_subnet.mysql_pg_subnet_az1.id
  route_table_id = aws_route_table.mysql_pg_rt.id
}

resource "aws_route_table_association" "mysql_pg_rta_az2" {
  subnet_id = aws_subnet.mysql_pg_subnet_az2.id
  route_table_id = aws_route_table.mysql_pg_rt.id
}

resource "aws_security_group" "mysql_pg_sg" {
  name = "mysql_pg_sg"
  vpc_id = aws_vpc.mysql_pg_vpc.id

  ingress {
    from_port = 3306
    to_port = 3306
    protocol = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  ingress {
    from_port = 5432
    to_port = 5432
    protocol = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

resource "aws_db_subnet_group" "mysql_pg_dbsg" {
  name = "mysql_pg_dbsg"
  subnet_ids = [aws_subnet.mysql_pg_subnet_az1.id, aws_subnet.mysql_pg_subnet_az2.id]
}
<|im_end|>
