# Create a variable for the AWS region
variable "aws_region" {
  type = string
  description = "The AWS region to deploy resources in"
  default = "us-west-2"
}

# Configure the AWS provider
provider "aws" {
  region = var.aws_region
}

# Create a VPC
resource "aws_vpc" "vpc" {
  cidr_block = "10.0.0.0/16"

  tags = {
    Name = "VPC"
  }
}

# Create two subnets in different AZs within the VPC
resource "aws_subnet" "subnet" {
  count = 2
  vpc_id = aws_vpc.vpc.id
  cidr_block = ["10.0.${count.index}.0/24", "10.0.${(count.index + 1) % 2}.0/24"]
  availability_zone = element(["us-west-2a", "us-west-2b"] , count.index)
  
  tags = {
    Name = "Subnet-${count.index}"
  }
}

# Create an internet gateway for the VPC
resource "aws_internet_gateway" "igw" {
  vpc_id = aws_vpc.vpc.id
}

# Create a route table for the VPC
resource "aws_route_table" "rt" {
  vpc_id = aws_vpc.vpc.id
}

# Associate the IGW with the VPC
resource "aws_route_table_association" "rt_assoc" {
  subnet_id = aws_subnet.subnet[0].id
  route_table_id = aws_route_table.rt.id
}

# Create a security group for the DB instances
resource "aws_security_group" "db_sg" {
  name = "db-sg"
  description = "Allow traffic from any IP"
  vpc_id = aws_vpc.vpc.id

  ingress {
    from_port = -1
    to_port = -1
    protocol = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  egress {
    from_port = 0
    to_port = 0
    protocol = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

# Create a DB subnet group
resource "aws_db_subnet_group" "db_subnet_group" {
  name = "db-subnet-group"
  subnet_ids = aws_subnet.subnet.*.id

  tags = {
    Name = "DB Subnet Group"
  }
}
<|im_end|>

# Outputs:
output "vpc_id" {
  value = aws_vpc.vpc.id
  description = "ID of the created VPC"
}

output "subnet_ids" {
  value = aws_subnet.subnet.*.id
  description = "IDs of the created subnets"
}

output "internet_gateway_id" {
  value = aws_internet_gateway.igw.id
  description = "ID of the created Internet Gateway"
}

output "route_table_id" {
  value = aws_route_table.rt.id
  description = "ID of the created Route Table"
}
