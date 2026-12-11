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

locals {
  vpc_cidr = "10.0.0.0/16"
  tags = {
    Terraform   = "true"
    Environment = "dev"
  }
}

# Use a data source to get available AZs in the current region
data "aws_availability_zones" "available" {
  state = "available"
}

#------------------------------------------------------------------------------
# VPC and Networking
#------------------------------------------------------------------------------

resource "aws_vpc" "main" {
  cidr_block           = local.vpc_cidr
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = merge(local.tags, {
    Name = "main-vpc"
  })
}

# An Internet Gateway is required for the public subnet to communicate with the internet.
resource "aws_internet_gateway" "main" {
  vpc_id = aws_vpc.main.id

  tags = merge(local.tags, {
    Name = "main-igw"
  })
}

# Elastic IP for the NAT Gateway.
# A NAT Gateway enables instances in private subnets to connect to the internet or other AWS services,
# but prevents the internet from initiating a connection with those instances.
resource "aws_eip" "nat" {
  domain = "vpc"

  tags = merge(local.tags, {
    Name = "main-nat-eip"
  })
}

resource "aws_subnet" "public" {
  vpc_id                  = aws_vpc.main.id
  cidr_block              = cidrsubnet(local.vpc_cidr, 8, 0)
  availability_zone       = data.aws_availability_zones.available.names[0]
  map_public_ip_on_launch = true # Instances in this subnet can be assigned public IPs.

  tags = merge(local.tags, {
    Name   = "public-subnet-1"
    Tier   = "Public"
    AZ     = data.aws_availability_zones.available.names[0]
    Region = "us-east-1"
  })
}

resource "aws_nat_gateway" "main" {
  allocation_id = aws_eip.nat.id
  subnet_id     = aws_subnet.public.id

  # Security Control: NAT Gateway provides secure, managed outbound internet access for private resources.
  tags = merge(local.tags, {
    Name = "main-nat-gw"
  })

  depends_on = [aws_internet_gateway.main]
}

resource "aws_subnet" "private" {
  vpc_id                  = aws_vpc.main.id
  cidr_block              = cidrsubnet(local.vpc_cidr, 8, 1)
  availability_zone       = data.aws_availability_zones.available.names[0]
  map_public_ip_on_launch = false # Security Control: Instances in private subnets should not have public IPs.

  tags = merge(local.tags, {
    Name   = "private-subnet-1"
    Tier   = "Private"
    AZ     = data.aws_availability_zones.available.names[0]
    Region = "us-east-1"
  })
}

# Route table for the public subnet, with a route to the Internet Gateway.
resource "aws_route_table" "public" {
  vpc_id = aws_vpc.main.id

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.main.id
  }

  tags = merge(local.tags, {
    Name = "public-route-table"
  })
}

resource "aws_route_table_association" "public" {
  subnet_id      = aws_subnet.public.id
  route_table_id = aws_route_table.public.id
}

# Route table for the private subnet, with a route to the NAT Gateway for outbound traffic.
resource "aws_route_table" "private" {
  vpc_id = aws_vpc.main.id

  route {
    cidr_block     = "0.0.0.0/0"
    nat_gateway_id = aws_nat_gateway.main.id
  }

  tags = merge(local.tags, {
    Name = "private-route-table"
  })
}

resource "aws_route_table_association" "private" {
  subnet_id      = aws_subnet.private.id
  route_table_id = aws_route_table.private.id
}

#------------------------------------------------------------------------------
# Logging and Monitoring (VPC Flow Logs)
#------------------------------------------------------------------------------

# Security Control: A customer-managed KMS key to encrypt CloudWatch logs.
resource "aws_kms_key" "flow_logs" {
  description             = "KMS key for encrypting VPC Flow Logs"
  deletion_window_in_days = 7
  enable_key_rotation     = true

  tags = merge(local.tags, {
    Name = "flow-logs-kms-key"
  })
}

resource "aws_kms_alias" "flow_logs" {
  name          = "alias/flow_logs_key"
  target_key_id = aws_kms_key.flow_logs.key_id
}

# Security Control: CloudWatch Log Group to store VPC Flow Logs.
resource "aws_cloudwatch_log_group" "flow_logs" {
  name              = "/aws/vpc/flow_logs/${aws_vpc.main.id}"
  retention_in_days = 90
  kms_key_id        = aws_kms_key.flow_logs.arn # Encrypt logs at rest

  tags = merge(local.tags, {
    Name = "vpc-flow-logs-group"
  })
}

# Security Control: IAM Role with a least-privilege policy for the Flow Logs service.
resource "aws_iam_role" "flow_logs" {
  name = "vpc-flow-logs-role"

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

  tags = merge(local.tags, {
    Name = "vpc-flow-logs-role"
  })
}

resource "aws_iam_role_policy" "flow_logs" {
  name = "vpc-flow-logs-policy"
  role = aws_iam_role.flow_logs.id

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
        Resource = aws_cloudwatch_log_group.flow_logs.arn
      },
    ]
  })
}

# Security Control: Enable VPC Flow Logs for all traffic (accepted and rejected).
resource "aws_flow_log" "main" {
  iam_role_arn         = aws_iam_role.flow_logs.arn
  log_destination      = aws_cloudwatch_log_group.flow_logs.arn
  log_destination_type = "cloud-watch-logs"
  traffic_type         = "ALL"
  vpc_id               = aws_vpc.main.id

  tags = merge(local.tags, {
    Name = "main-vpc-flow-log"
  })
}
