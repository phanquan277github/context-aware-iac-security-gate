variable "region" {
  type        = string
  description = "AWS Region for VPC"
  default     = "us-west-2"
}

variable "vpc_cidr" {
  type        = string
  description = "VPC CIDR block"
  default     = "10.0.0.0/16"
}

variable "az1" {
  type        = string
  description = "Availability zone 1 for subnets"
  default     = "us-west-2a"
}

variable "az2" {
  type        = string
  description = "Availability zone 2 for subnets"
  default     = "us-west-2b"
}

variable "vpc_name" {
  type        = string
  description = "VPC Name tag"
  default     = "example-vpc"
}

provider "aws" {
  region = var.region
}

resource "aws_vpc" "example-vpc" {
  cidr_block           = var.vpc_cidr
  instance_tenancy     = "default"
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = {
    Name = var.vpc_name
  }
}

resource "aws_subnet" "example-subnet-az1" {
  cidr_block              = cidrsubnet(var.vpc_cidr, 8, 1)
  availability_zone       = var.az1
  vpc_id                  = aws_vpc.example-vpc.id
  map_public_ip_on_launch = true

  tags = {
    Name = "example-subnet-az1"
  }
}

resource "aws_subnet" "example-subnet-az2" {
  cidr_block              = cidrsubnet(var.vpc_cidr, 8, 2)
  availability_zone       = var.az2
  vpc_id                  = aws_vpc.example-vpc.id
  map_public_ip_on_launch = true

  tags = {
    Name = "example-subnet-az2"
  }
}

resource "aws_internet_gateway" "example-vpc-igw" {
  vpc_id = aws_vpc.example-vpc.id

  tags = {
    Name = "example-vpc-igw"
  }
}

resource "aws_route_table" "example-vpc-route-table" {
  vpc_id = aws_vpc.example-vpc.id

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.example-vpc-igw.id
  }
}

resource "aws_route_table_association" "example-subnet-az1-rta" {
  subnet_id      = aws_subnet.example-subnet-az1.id
  route_table_id = aws_route_table.example-vpc-route-table.id
}

resource "aws_route_table_association" "example-subnet-az2-rta" {
  subnet_id      = aws_subnet.example-subnet-az2.id
  route_table_id = aws_route_table.example-vpc-route-table.id
}

resource "aws_security_group" "example-security-group" {
  name        = "example-security-group"
  description = "Allow access to MySQL and PostgreSQL databases from any IP"
  vpc_id      = aws_vpc.example-vpc.id

  ingress {
    description = "Allow access to MySQL from any IP"
    from_port   = 3306
    to_port     = 3306
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  ingress {
    description = "Allow access to PostgreSQL from any IP"
    from_port   = 5432
    to_port     = 5432
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  egress {
    description = "Allow outbound traffic from any IP"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

resource "aws_db_subnet_group" "example-subnet-group" {
  name       = "example-subnet-group"
  subnet_ids = [aws_subnet.example-subnet-az1.id, aws_subnet.example-subnet-az2.id]

  tags = {
    Name = "example-subnet-group"
  }
}
