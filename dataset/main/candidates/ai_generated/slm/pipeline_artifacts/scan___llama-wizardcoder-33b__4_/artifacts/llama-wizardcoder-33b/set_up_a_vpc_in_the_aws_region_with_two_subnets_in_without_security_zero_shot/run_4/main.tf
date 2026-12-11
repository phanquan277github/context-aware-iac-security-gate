provider "aws" {
  version = ">=5.0"
  region  = "us-west-2"
}

variable "vpc_cidr_block" {
  type        = string
  description = "The CIDR block for the VPC"
  default     = "10.0.0.0/16"
}

variable "subnet_cidr_blocks" {
  type        = list(string)
  description = "The CIDR blocks for the subnets"
  default     = ["10.0.1.0/24", "10.0.2.0/24"]
}

variable "availability_zones" {
  type        = list(string)
  description = "The availability zones for the subnets"
  default     = ["us-west-2a", "us-west-2b"]
}

resource "aws_vpc" "example" {
  cidr_block = var.vpc_cidr_block
}

resource "aws_internet_gateway" "example" {
  vpc_id = aws_vpc.example.id
}

resource "aws_subnet" "example" {
  count                   = length(var.availability_zones)
  vpc_id                  = aws_vpc.example.id
  cidr_block              = var.subnet_cidr_blocks[count.index]
  availability_zone      = var.availability_zones[count.index]
  map_public_ip_on_launch = true
}

resource "aws_route_table" "example" {
  vpc_id = aws_vpc.example.id

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.example.id
  }
}

resource "aws_route_table_association" "example" {
  count          = length(aws_subnet.example[*].id)
  subnet_id      = aws_subnet.example[count.index].id
  route_table_id = aws_route_table.example.id
}

resource "aws_security_group" "example" {
  name        = "allow_mysql_and_postgres"
  description = "Security group for allowing MySQL and PostgreSQL traffic"
  vpc_id      = aws_vpc.example.id

  ingress {
    from_port   = 3306
    to_port     = 3306
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  ingress {
    from_port   = 5432
    to_port     = 5432
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

resource "aws_db_subnet_group" "example" {
  name       = "example"
  subnet_ids = aws_subnet.example[*].id

  tags = {
    Name = "example"
  }
}

output "vpc_id" {
  value = aws_vpc.example.id
}

output "subnet_ids" {
  value = aws_subnet.example[*].id
}

output "route_table_id" {
  value = aws_route_table.example.id
}

output "security_group_id" {
  value = aws_security_group.example.id
}

output "db_subnet_group_id" {
  value = aws_db_subnet_group.example.id
}
