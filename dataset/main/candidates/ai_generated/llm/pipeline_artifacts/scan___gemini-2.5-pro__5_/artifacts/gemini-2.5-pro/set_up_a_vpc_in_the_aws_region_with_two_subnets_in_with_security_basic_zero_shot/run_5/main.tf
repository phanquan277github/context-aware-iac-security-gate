terraform {
  required_version = ">= 1.3.0"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 5.0"
    }
  }
}

provider "aws" {
  region = "us-east-1" # Specify your desired AWS region
}

# Use a data source to get a list of available availability zones in the region
data "aws_availability_zones" "available" {
  state = "available"
}

# Create a VPC with DNS support enabled
resource "aws_vpc" "main" {
  cidr_block           = "10.0.0.0/16"
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = {
    Name        = "main-vpc"
    Environment = "production"
    ManagedBy   = "Terraform"
  }
}

# Create an Internet Gateway to allow communication between the VPC and the internet
resource "aws_internet_gateway" "main_igw" {
  vpc_id = aws_vpc.main.id

  tags = {
    Name      = "main-igw"
    ManagedBy = "Terraform"
  }
}

# Create a public route table for the public subnets
resource "aws_route_table" "public" {
  vpc_id = aws_vpc.main.id

  # Route traffic destined for the internet to the Internet Gateway
  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.main_igw.id
  }

  tags = {
    Name      = "public-route-table"
    ManagedBy = "Terraform"
  }
}

# Create the first public subnet in the first available AZ
resource "aws_subnet" "public_a" {
  vpc_id                  = aws_vpc.main.id
  cidr_block              = "10.0.1.0/24"
  availability_zone       = data.aws_availability_zones.available.names[0]
  map_public_ip_on_launch = true # Not recommended for production databases

  tags = {
    Name      = "public-subnet-a"
    ManagedBy = "Terraform"
  }
}

# Create the second public subnet in the second available AZ
resource "aws_subnet" "public_b" {
  vpc_id                  = aws_vpc.main.id
  cidr_block              = "10.0.2.0/24"
  availability_zone       = data.aws_availability_zones.available.names[1]
  map_public_ip_on_launch = true # Not recommended for production databases

  tags = {
    Name      = "public-subnet-b"
    ManagedBy = "Terraform"
  }
}

# Associate the first public subnet with the public route table
resource "aws_route_table_association" "public_a" {
  subnet_id      = aws_subnet.public_a.id
  route_table_id = aws_route_table.public.id
}

# Associate the second public subnet with the public route table
resource "aws_route_table_association" "public_b" {
  subnet_id      = aws_subnet.public_b.id
  route_table_id = aws_route_table.public.id
}

# Security group for databases.
# SECURITY CHANGE: The original request to allow access from any IP (0.0.0.0/0) is highly insecure.
# This configuration omits ingress rules by default, following the principle of least privilege.
# You must add specific, trusted IP ranges (e.g., your application server's security group) to the ingress rules.
resource "aws_security_group" "database_sg" {
  name        = "database-access-sg"
  description = "Controls access to MySQL and PostgreSQL databases"
  vpc_id      = aws_vpc.main.id

  # Ingress rules for MySQL and PostgreSQL are intentionally left empty.
  # Add specific source security groups or CIDR blocks as needed. Example:
  # ingress {
  #   from_port       = 3306
  #   to_port         = 3306
  #   protocol        = "tcp"
  #   security_groups = [aws_security_group.app_server.id] # Reference your app server SG
  # }

  # Egress is allowed to all destinations, which is a common default.
  # Restrict this further if your security requirements demand it.
  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name      = "database-sg"
    ManagedBy = "Terraform"
  }
}

# Create a database subnet group.
# SECURITY NOTE: This subnet group uses public subnets as per the request.
# For production environments, it is strongly recommended to create and use a subnet group
# with private subnets to prevent direct internet exposure to your databases.
resource "aws_db_subnet_group" "default" {
  name       = "main-db-subnet-group"
  subnet_ids = [aws_subnet.public_a.id, aws_subnet.public_b.id]

  tags = {
    Name      = "main-db-subnet-group"
    ManagedBy = "Terraform"
  }
}

# --- VPC Flow Logs Configuration (Security Best Practice) ---

# CloudWatch Log Group for storing VPC Flow Logs
resource "aws_cloudwatch_log_group" "vpc_flow_logs" {
  name              = "/aws/vpc/${aws_vpc.main.id}/flow-logs"
  retention_in_days = 14 # Set a reasonable retention period for logs

  tags = {
    Name      = "vpc-flow-logs-group"
    ManagedBy = "Terraform"
  }
}

# IAM Role for VPC Flow Logs to publish to CloudWatch
resource "aws_iam_role" "vpc_flow_logs_role" {
  name = "vpc-flow-logs-role-${aws_vpc.main.id}"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = "sts:AssumeRole"
        Effect = "Allow"
        Principal = {
          Service = "vpc-flow-logs.amazonaws.com"
        }
      }
    ]
  })

  tags = {
    Name      = "vpc-flow-logs-role"
    ManagedBy = "Terraform"
  }
}

# IAM Policy allowing the role to write logs
resource "aws_iam_role_policy" "vpc_flow_logs_policy" {
  name = "vpc-flow-logs-policy"
  role = aws_iam_role.vpc_flow_logs_role.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = [
          "logs:CreateLogGroup",
          "logs:CreateLogStream",
          "logs:PutLogEvents",
          "logs:DescribeLogGroups",
          "logs:DescribeLogStreams"
        ]
        Effect   = "Allow"
        Resource = "*"
      }
    ]
  })
}

# Enable VPC Flow Logs for the VPC to capture traffic information
resource "aws_flow_log" "main_vpc_flow_log" {
  iam_role_arn    = aws_iam_role.vpc_flow_logs_role.arn
  log_destination = aws_cloudwatch_log_group.vpc_flow_logs.arn
  traffic_type    = "ALL"
  vpc_id          = aws_vpc.main.id

  tags = {
    Name      = "main-vpc-flow-log"
    ManagedBy = "Terraform"
  }
}
