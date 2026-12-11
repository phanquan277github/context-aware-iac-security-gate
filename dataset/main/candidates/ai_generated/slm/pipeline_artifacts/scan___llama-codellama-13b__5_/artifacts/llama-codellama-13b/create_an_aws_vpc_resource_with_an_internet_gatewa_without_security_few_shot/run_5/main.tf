variable "aws_region" {
  type        = string
  description = "AWS Region for resources"
  default     = "us-east-1"
}

variable "cidr_block" {
  type        = string
  description = "CIDR block for routing traffic through the Internet Gateway"
  default     = "10.0.0.0/16"
}

provider "aws" {
  region = var.aws_region
}

resource "aws_vpc" "main" {
  cidr_block = "10.0.0.0/16"

  tags = {
    Name = "main-vpc"
  }
}

resource "aws_internet_gateway" "main" {
  vpc_id = aws_vpc.main.id

  tags = {
    Name = "main-igw"
  }
}

resource "aws_route_table" "main" {
  vpc_id = aws_vpc.main.id

  tags = {
    Name = "main-route-table"
  }
}

resource "aws_route" "main" {
  route_table_id         = aws_route_table.main.id
  destination_cidr_block = var.cidr_block
  gateway_id             = aws_internet_gateway.main.id
}

resource "aws_vpc_attachment" "main" {
  vpc_id              = aws_vpc.main.id
  subnet_ids          = [aws_subnet.main.id]
  transit_gateway_id  = aws_ec2_transit_gateway.main.id
  transit_gateway_default_route_table_association = false
  transit_gateway_default_route_table_propagation = false
}

resource "aws_ec2_transit_gateway" "main" {
  tags = {
    Name = "main-tgw"
  }
}

resource "aws_subnet" "main" {
  cidr_block        = cidrsubnet(aws_vpc.main.cidr_block, 4, 0)
  vpc_id            = aws_vpc.main.id
  availability_zone = "us-east-1a"

  tags = {
    Name = "main-subnet"
  }
}
