terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 5.0"
    }
  }
}

provider "aws" {
  region = "us-east-1"
}

data "aws_availability_zones" "available" {
  state = "available"
}

# KMS key for encrypting CloudWatch logs for VPC Flow Logs
resource "aws_kms_key" "flow_logs_key" {
  description             = "KMS key for encrypting VPC Flow Log data in CloudWatch"
  deletion_window_in_days = 10
  enable_key_rotation     = true

  tags = {
    Name = "flow-logs-encryption-key"
  }
}

# CloudWatch log group for VPC Flow Logs, with retention and encryption
resource "aws_cloudwatch_log_group" "vpc_flow_logs" {
  name              = "${aws_vpc.main.id}-flow-logs"
  retention_in_days = 90
  kms_key_id        = aws_kms_key.flow_logs_key.arn

  tags = {
    Name = "vpc-flow-logs"
  }
}

# IAM role and policy to allow VPC Flow Logs to publish to CloudWatch
resource "aws_iam_role" "flow_logs_role" {
  name = "vpc-flow-logs-publishing-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = "sts:AssumeRole"
        Effect = "Allow"
        Principal = {
          Service = "vpc-flow-logs.amazonaws.com"
        }
      },
    ]
  })

  tags = {
    Name = "vpc-flow-logs-publishing-role"
  }
}

resource "aws_iam_policy" "flow_logs_policy" {
  name        = "vpc-flow-logs-publishing-policy"
  description = "Allows VPC Flow Logs to publish logs to CloudWatch"

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = [
          "logs:CreateLogStream",
          "logs:PutLogEvents",
          "logs:DescribeLogStreams"
        ]
        Effect   = "Allow"
        Resource = aws_cloudwatch_log_group.vpc_flow_logs.arn
      },
    ]
  })
}

resource "aws_iam_role_policy_attachment" "flow_logs_attachment" {
  role       = aws_iam_role.flow_logs_role.name
  policy_arn = aws_iam_policy.flow_logs_policy.arn
}

# Main VPC
resource "aws_vpc" "main" {
  cidr_block           = "10.0.0.0/16"
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = {
    Name = "secure-main-vpc"
  }
}

# VPC Flow Logs resource
resource "aws_flow_log" "main" {
  log_destination      = aws_cloudwatch_log_group.vpc_flow_logs.arn
  log_destination_type = "cloud-watch-logs"
  traffic_type         = "ALL"
  vpc_id               = aws_vpc.main.id
  iam_role_arn         = aws_iam_role.flow_logs_role.arn

  tags = {
    Name = "main-vpc-flow-log"
  }
}

# Public Subnets (for load balancers, NAT gateways, etc.)
resource "aws_subnet" "public" {
  count                   = 2
  vpc_id                  = aws_vpc.main.id
  cidr_block              = "10.0.${count.index + 1}.0/24"
  availability_zone       = data.aws_availability_zones.available.names[count.index]
  map_public_ip_on_launch = false

  tags = {
    Name = "public-subnet-${count.index + 1}"
  }
}

# Private Subnets (for databases, application instances, etc.)
resource "aws_subnet" "private" {
  count                   = 2
  vpc_id                  = aws_vpc.main.id
  cidr_block              = "10.0.${count.index + 101}.0/24"
  availability_zone       = data.aws_availability_zones.available.names[count.index]
  map_public_ip_on_launch = false

  tags = {
    Name = "private-subnet-${count.index + 1}"
  }
}

# Internet Gateway for public subnets
resource "aws_internet_gateway" "main" {
  vpc_id = aws_vpc.main.id

  tags = {
    Name = "main-igw"
  }
}

# Elastic IP for NAT Gateway
resource "aws_eip" "nat" {
  domain = "vpc"

  tags = {
    Name = "main-nat-gateway-eip"
  }
}

# NAT Gateway for private subnets' outbound internet access
resource "aws_nat_gateway" "main" {
  allocation_id = aws_eip.nat.id
  subnet_id     = aws_subnet.public[0].id

  tags = {
    Name = "main-nat-gateway"
  }

  depends_on = [aws_internet_gateway.main]
}

# Public Route Table
resource "aws_route_table" "public" {
  vpc_id = aws_vpc.main.id

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.main.id
  }

  tags = {
    Name = "public-route-table"
  }
}

# Private Route Table
resource "aws_route_table" "private" {
  vpc_id = aws_vpc.main.id

  route {
    cidr_block     = "0.0.0.0/0"
    nat_gateway_id = aws_nat_gateway.main.id
  }

  tags = {
    Name = "private-route-table"
  }
}

# Route Table Associations
resource "aws_route_table_association" "public" {
  count          = 2
  subnet_id      = aws_subnet.public[count.index].id
  route_table_id = aws_route_table.public.id
}

resource "aws_route_table_association" "private" {
  count          = 2
  subnet_id      = aws_subnet.private[count.index].id
  route_table_id = aws_route_table.private.id
}

# Secure Database Security Group
# NOTE: Ingress from 0.0.0.0/0 is a critical security violation.
# This security group allows NO ingress traffic by default.
# Add specific ingress rules from trusted sources (e.g., an application security group) as needed.
resource "aws_security_group" "db_secure_sg" {
  name        = "db-secure-sg"
  description = "Secure security group for RDS databases. No public ingress allowed."
  vpc_id      = aws_vpc.main.id

  # Ingress block is intentionally omitted to deny all inbound traffic by default.
  # Example of a secure ingress rule from an application SG:
  # ingress {
  #   description     = "Allow traffic from application layer"
  #   from_port       = 5432
  #   to_port         = 5432
  #   protocol        = "tcp"
  #   security_groups = [aws_security_group.app_sg.id]
  # }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
    description = "Allow all outbound traffic"
  }

  tags = {
    Name = "db-secure-sg"
  }
}

# Database Subnet Group using the secure private subnets
resource "aws_db_subnet_group" "default" {
  name        = "secure-db-subnet-group"
  subnet_ids  = aws_subnet.private[*].id
  description = "DB subnet group for RDS in private subnets"

  tags = {
    Name = "secure-db-subnet-group"
  }
}
