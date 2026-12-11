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
  vpc_cidr_block = "10.0.0.0/16"
  tags = {
    Terraform   = "true"
    Environment = "dev"
  }
}

#------------------------------------------------------------------------------
# VPC and Networking Core Components
#------------------------------------------------------------------------------

resource "aws_vpc" "main" {
  cidr_block           = local.vpc_cidr_block
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = merge(
    local.tags,
    {
      Name = "main-vpc"
    }
  )
}

resource "aws_internet_gateway" "main" {
  vpc_id = aws_vpc.main.id

  tags = merge(
    local.tags,
    {
      Name = "main-igw"
    }
  )
}

resource "aws_subnet" "public" {
  vpc_id                  = aws_vpc.main.id
  cidr_block              = "10.0.1.0/24"
  availability_zone       = "us-east-1a"
  map_public_ip_on_launch = true # Required for a public subnet

  tags = merge(
    local.tags,
    {
      Name   = "public-subnet-1"
      Tier   = "Public"
      AZ     = "us-east-1a"
    }
  )
}

resource "aws_subnet" "private" {
  vpc_id                  = aws_vpc.main.id
  cidr_block              = "10.0.2.0/24"
  availability_zone       = "us-east-1a"
  map_public_ip_on_launch = false # Best practice for private subnets

  tags = merge(
    local.tags,
    {
      Name   = "private-subnet-1"
      Tier   = "Private"
      AZ     = "us-east-1a"
    }
  )
}

#------------------------------------------------------------------------------
# Routing for Public Subnet (via Internet Gateway)
#------------------------------------------------------------------------------

resource "aws_route_table" "public" {
  vpc_id = aws_vpc.main.id

  # Route traffic destined for the internet to the Internet Gateway
  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.main.id
  }

  tags = merge(
    local.tags,
    {
      Name = "public-route-table"
    }
  )
}

resource "aws_route_table_association" "public" {
  subnet_id      = aws_subnet.public.id
  route_table_id = aws_route_table.public.id
}

#------------------------------------------------------------------------------
# Routing for Private Subnet (via NAT Gateway)
#------------------------------------------------------------------------------

resource "aws_eip" "nat" {
  domain = "vpc"
  depends_on = [aws_internet_gateway.main]

  tags = merge(
    local.tags,
    {
      Name = "nat-gateway-eip"
    }
  )
}

resource "aws_nat_gateway" "main" {
  allocation_id = aws_eip.nat.id
  subnet_id     = aws_subnet.public.id # NAT Gateway must reside in a public subnet

  tags = merge(
    local.tags,
    {
      Name = "main-nat-gateway"
    }
  )

  depends_on = [aws_internet_gateway.main]
}

resource "aws_route_table" "private" {
  vpc_id = aws_vpc.main.id

  # Route traffic destined for the internet to the NAT Gateway
  route {
    cidr_block     = "0.0.0.0/0"
    nat_gateway_id = aws_nat_gateway.main.id
  }

  tags = merge(
    local.tags,
    {
      Name = "private-route-table"
    }
  )
}

resource "aws_route_table_association" "private" {
  subnet_id      = aws_subnet.private.id
  route_table_id = aws_route_table.private.id
}

#------------------------------------------------------------------------------
# Security Controls: Logging, Monitoring, and Encryption
#------------------------------------------------------------------------------

# KMS Customer-Managed Key for encrypting logs
resource "aws_kms_key" "flow_logs" {
  description             = "KMS key for encrypting VPC Flow Logs"
  deletion_window_in_days = 7
  enable_key_rotation     = true

  tags = merge(
    local.tags,
    {
      Name = "vpc-flow-logs-kms-key"
    }
  )
}

# CloudWatch Log Group to store VPC Flow Logs
resource "aws_cloudwatch_log_group" "flow_logs" {
  name              = "/aws/vpc/flow-logs/${aws_vpc.main.id}"
  retention_in_days = 90 # Set a log retention period
  kms_key_id        = aws_kms_key.flow_logs.arn

  tags = merge(
    local.tags,
    {
      Name = "vpc-flow-logs-group"
    }
  )
}

# IAM Role for VPC Flow Logs to write to CloudWatch
resource "aws_iam_role" "flow_logs" {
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
      },
    ]
  })

  tags = merge(
    local.tags,
    {
      Name = "vpc-flow-logs-role"
    }
  )
}

# Least-privilege IAM Policy for the Flow Logs role
resource "aws_iam_policy" "flow_logs" {
  name        = "vpc-flow-logs-policy-${aws_vpc.main.id}"
  description = "Allows VPC Flow Logs to publish to CloudWatch Logs"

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
        Resource = "${aws_cloudwatch_log_group.flow_logs.arn}:*"
      },
    ]
  })
}

resource "aws_iam_role_policy_attachment" "flow_logs" {
  role       = aws_iam_role.flow_logs.name
  policy_arn = aws_iam_policy.flow_logs.arn
}

# Enable VPC Flow Logs for comprehensive traffic monitoring
resource "aws_flow_log" "main" {
  iam_role_arn         = aws_iam_role.flow_logs.arn
  log_destination_type = "cloud-watch-logs"
  log_group_name       = aws_cloudwatch_log_group.flow_logs.name
  traffic_type         = "ALL"
  vpc_id               = aws_vpc.main.id
  # Log format includes security-relevant fields
  log_format = "$${version} $${account-id} $${interface-id} $${srcaddr} $${dstaddr} $${srcport} $${dstport} $${protocol} $${packets} $${bytes} $${start} $${end} $${action} $${log-status} $${vpc-id} $${subnet-id} $${instance-id} $${tcp-flags} $${type} $${pkt-srcaddr} $${pkt-dstaddr} $${region} $${az-id} $${sublocation-type} $${sublocation-id} $${pkt-src-aws-service} $${pkt-dst-aws-service} $${flow-direction} $${traffic-path}"

  tags = merge(
    local.tags,
    {
      Name = "main-vpc-flow-logs"
    }
  )
}

#------------------------------------------------------------------------------
# Security Controls: Default Security Group
#------------------------------------------------------------------------------

# Modify the default security group to deny all traffic by default.
# Specific, permissive security groups should be created for resources.
resource "aws_default_security_group" "main" {
  vpc_id = aws_vpc.main.id

  # Deny all ingress traffic by default
  ingress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["127.0.0.1/32"] # Using a non-routable CIDR to effectively block all
    description = "Block all ingress traffic by default"
  }

  # Deny all egress traffic by default
  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["127.0.0.1/32"] # Using a non-routable CIDR to effectively block all
    description = "Block all egress traffic by default"
  }

  tags = merge(
    local.tags,
    {
      Name = "default-security-group-deny-all"
    }
  )
}
