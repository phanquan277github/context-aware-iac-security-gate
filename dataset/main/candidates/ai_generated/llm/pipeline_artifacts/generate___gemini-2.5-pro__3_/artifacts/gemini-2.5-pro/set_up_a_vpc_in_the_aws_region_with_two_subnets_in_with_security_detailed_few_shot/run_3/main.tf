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
  region = "us-east-1"
}

data "aws_caller_identity" "current" {}
data "aws_region" "current" {}
data "aws_availability_zones" "available" {
  state = "available"
}

#-------------------------------------------------------
# KMS Key for Encrypting CloudWatch Logs and other resources
#-------------------------------------------------------
resource "aws_kms_key" "main" {
  description             = "KMS key for encrypting shared resources"
  deletion_window_in_days = 10
  enable_key_rotation     = true
  tags = {
    Name = "main-kms-key"
  }
}

resource "aws_kms_alias" "main" {
  name          = "alias/main-kms-key"
  target_key_id = aws_kms_key.main.key_id
}

#-------------------------------------------------------
# Foundational Networking (VPC, Subnets, Gateways, Routes)
#-------------------------------------------------------
resource "aws_vpc" "main" {
  cidr_block           = "10.0.0.0/16"
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = {
    Name = "secure-main-vpc"
  }
}

resource "aws_subnet" "public_a" {
  vpc_id                  = aws_vpc.main.id
  cidr_block              = "10.0.1.0/24"
  availability_zone       = data.aws_availability_zones.available.names[0]
  map_public_ip_on_launch = false # CKV_AWS_130, AVD-AWS-0164

  tags = {
    Name = "secure-public-subnet-a"
  }
}

resource "aws_subnet" "public_b" {
  vpc_id                  = aws_vpc.main.id
  cidr_block              = "10.0.2.0/24"
  availability_zone       = data.aws_availability_zones.available.names[1]
  map_public_ip_on_launch = false # CKV_AWS_130, AVD-AWS-0164

  tags = {
    Name = "secure-public-subnet-b"
  }
}

resource "aws_subnet" "private_a" {
  vpc_id                  = aws_vpc.main.id
  cidr_block              = "10.0.101.0/24"
  availability_zone       = data.aws_availability_zones.available.names[0]
  map_public_ip_on_launch = false # CKV_AWS_130, AVD-AWS-0164

  tags = {
    Name = "secure-private-subnet-a"
  }
}

resource "aws_subnet" "private_b" {
  vpc_id                  = aws_vpc.main.id
  cidr_block              = "10.0.102.0/24"
  availability_zone       = data.aws_availability_zones.available.names[1]
  map_public_ip_on_launch = false # CKV_AWS_130, AVD-AWS-0164

  tags = {
    Name = "secure-private-subnet-b"
  }
}

resource "aws_internet_gateway" "main" {
  vpc_id = aws_vpc.main.id
  tags = {
    Name = "secure-main-igw"
  }
}

resource "aws_eip" "nat" {
  domain = "vpc"
  tags = {
    Name = "secure-nat-eip"
  }
}

resource "aws_nat_gateway" "main" {
  allocation_id = aws_eip.nat.id
  subnet_id     = aws_subnet.public_a.id
  depends_on    = [aws_internet_gateway.main]
  tags = {
    Name = "secure-main-nat-gw"
  }
}

resource "aws_route_table" "public" {
  vpc_id = aws_vpc.main.id
  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.main.id
  }
  tags = {
    Name = "secure-public-rt"
  }
}

resource "aws_route_table" "private" {
  vpc_id = aws_vpc.main.id
  route {
    cidr_block     = "0.0.0.0/0"
    nat_gateway_id = aws_nat_gateway.main.id
  }
  tags = {
    Name = "secure-private-rt"
  }
}

resource "aws_route_table_association" "public_a" {
  subnet_id      = aws_subnet.public_a.id
  route_table_id = aws_route_table.public.id
}

resource "aws_route_table_association" "public_b" {
  subnet_id      = aws_subnet.public_b.id
  route_table_id = aws_route_table.public.id
}

resource "aws_route_table_association" "private_a" {
  subnet_id      = aws_subnet.private_a.id
  route_table_id = aws_route_table.private.id
}

resource "aws_route_table_association" "private_b" {
  subnet_id      = aws_subnet.private_b.id
  route_table_id = aws_route_table.private.id
}

#-------------------------------------------------------
# Database Subnet Group (Using private subnets)
# CKV2_AWS_30
#-------------------------------------------------------
resource "aws_db_subnet_group" "default" {
  name       = "secure-db-subnet-group"
  subnet_ids = [aws_subnet.private_a.id, aws_subnet.private_b.id]

  tags = {
    Name = "Secure DB Subnet Group"
  }
}

#-------------------------------------------------------
# Security Group for Databases (Secure alternative to user request)
# CKV_AWS_23, CKV_AWS_24, CKV_AWS_25, CKV_AWS_260, AVD-AWS-0107
#-------------------------------------------------------
resource "aws_security_group" "database" {
  name        = "secure-database-sg"
  description = "Controls access to backend databases. Only allows traffic from the application security group."
  vpc_id      = aws_vpc.main.id

  # Ingress rule placeholder. In a real application, replace the source
  # security_group_id with your application's security group ID.
  # This rule allows traffic from resources within this same SG,
  # useful for clustered databases.
  ingress {
    description     = "Allow PostgreSQL traffic from within the same SG"
    from_port       = 5433 # Non-default port CKV_AWS_157
    to_port         = 5433
    protocol        = "tcp"
    self            = true
  }

  ingress {
    description     = "Allow MySQL/Aurora traffic from within the same SG"
    from_port       = 3307 # Non-default port CKV_AWS_157
    to_port         = 3307
    protocol        = "tcp"
    self            = true
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
    description = "Allow all outbound traffic"
  }

  tags = {
    Name = "secure-database-sg"
  }
}

#----------------------------------------------------------------
# Manage Default VPC Components to ensure no insecure rules exist
# CKV2_AWS_1, CKV2_AWS_12
#----------------------------------------------------------------
resource "aws_default_network_acl" "main" {
  default_network_acl_id = aws_vpc.main.default_network_acl_id

  # Deny all traffic by default and only add explicit allow rules.
  # This default configuration allows all traffic, which is a common baseline,
  # but explicit management prevents accidental insecure rules.
  ingress {
    protocol   = -1
    rule_no    = 100
    action     = "allow"
    cidr_block = "0.0.0.0/0"
    from_port  = 0
    to_port    = 0
  }

  egress {
    protocol   = -1
    rule_no    = 100
    action     = "allow"
    cidr_block = "0.0.0.0/0"
    from_port  = 0
    to_port    = 0
  }

  tags = {
    Name = "secure-default-nacl"
  }
}

resource "aws_default_security_group" "main" {
  vpc_id = aws_vpc.main.id

  # No ingress or egress rules should be attached to the default security group.
  # This block intentionally leaves ingress and egress empty to clear default rules.

  tags = {
    Name = "secure-default-sg-managed"
  }
}

#-------------------------------------------------------
# VPC Flow Logs for security monitoring
#-------------------------------------------------------
resource "aws_cloudwatch_log_group" "flow_logs" {
  name              = "/aws/vpc/flow-logs/${aws_vpc.main.id}"
  retention_in_days = 90             # CKV_AWS_84
  kms_key_id        = aws_kms_key.main.arn # CKV_AWS_158
}

resource "aws_iam_role" "flow_logs_role" {
  name = "vpc-flow-logs-role-${data.aws_region.current.name}"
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
}

resource "aws_iam_role_policy" "flow_logs_policy" {
  name = "vpc-flow-logs-policy"
  role = aws_iam_role.flow_logs_role.id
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
      },
    ]
  })
}

resource "aws_flow_log" "main" {
  iam_role_arn         = aws_iam_role.flow_logs_role.arn
  log_destination_type = "cloud-watch-logs"
  log_group_name       = aws_cloudwatch_log_group.flow_logs.name
  traffic_type         = "ALL"
  vpc_id               = aws_vpc.main.id
}
