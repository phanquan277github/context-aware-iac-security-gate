# Define required provider
provider "aws" {
  region  = "your-region"
  version = "3.x"
}

# Create VPC
resource "aws_vpc" "default" {
  cidr_block = "10.0.0.0/16"
}

# Create two subnets in different AZs
resource "aws_subnet" "public_a" {
  vpc_id     = aws_vpc.default.id
  cidr_block = "10.0.1.0/24"
  availability_zone = "us-west-2a"
}

resource "aws_subnet" "public_b" {
  vpc_id     = aws_vpc.default.id
  cidr_block = "10.0.2.0/24"
  availability_zone = "us-west-2b"
}

# Create internet gateway
resource "aws_internet_gateway" "default" {
  vpc_id = aws_vpc.default.id
}

# Create route table and associate it with internet gateway
resource "aws_route_table" "rt" {
  vpc_id = aws_vpc.default.id
}

resource "aws_route_table_association" "a" {
  subnet_id      = aws_subnet.public_a.id
  route_table_id = aws_route_table.rt.id
}

resource "aws_route_table_association" "b" {
  subnet_id      = aws_subnet.public_b.id
  route_table_id = aws_route_table.rt.id
}

# Create security group for database access
resource "aws_security_group" "db" {
  name        = "allow_db_access"
  description = "Allow inbound access to MySQL/PostgreSQL"
  vpc_id      = aws_vpc.default.id
  
  ingress {
    from_port   = 3306 # MySQL
    to_port     = 3306
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }
  
  ingress {
    from_port   = 5432 # PostgreSQL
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

# Create a database subnet group
resource "aws_db_subnet_group" "main" {
  name       = "main"
  subnet_ids = [aws_subnet.public_a.id, aws_subnet.public_b.id]

  tags = {
    Name = "My DB subnet group"
  }
}
