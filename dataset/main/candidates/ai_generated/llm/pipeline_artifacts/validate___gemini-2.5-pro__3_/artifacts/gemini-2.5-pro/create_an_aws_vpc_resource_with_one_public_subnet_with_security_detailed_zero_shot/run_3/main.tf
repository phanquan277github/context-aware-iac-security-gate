terraform {
  required_version = ">= 1.5"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
}

provider "aws" {
  region = "us-east-1" # Specify your desired AWS region
}

locals {
  project_name = "secure-vpc-project"
  common_tags = {
    Project   = "secure-vpc-project"
    ManagedBy = "Terraform"
    Tier      = "Network"
  }
}

data "aws_caller_identity" "current" {}
data "aws_region" "current" {}

#------------------------------------------------------------------------------
# KMS Key for encrypting all logs
# CKV_AWS_7: Ensure KMS key rotation is enabled
# AVD-AWS-0065: A KMS key should be configured with rotation enabled.
#------------------------------------------------------------------------------
resource "aws_kms_key" "logs" {
  description             = "KMS CMK for encrypting all logs"
  enable_key_rotation     = true
  deletion_window_in_days = 7

  tags = merge(
    local.common_tags,
    {
      Name = "${local.project_name}-logs-key"
    }
  )
}

#------------------------------------------------------------------------------
# CloudWatch Log Group for VPC Flow Logs
# CKV_AWS_158: Ensure CloudWatch log groups are encrypted
# AVD-AWS-0017: CloudWatch log group should be encrypted.
#------------------------------------------------------------------------------
resource "aws_cloudwatch_log_group" "vpc_flow_logs" {
  name              = "/aws/vpc/${local.project_name}-flow-logs"
  retention_in_days = 90
  kms_key_id        = aws_kms_key.logs.arn

  tags = merge(
    local.common_tags,
    {
      Name = "${local.project_name}-vpc-flow-logs-lg"
    }
  )
}

#------------------------------------------------------------------------------
# IAM Role for VPC Flow Logs to write to CloudWatch
#------------------------------------------------------------------------------
resource "aws_iam_role" "vpc_flow_logs" {
  name = "${local.project_name}-vpc-flow-logs-role"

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
    local.common_tags,
    {
      Name = "${local.project_name}-vpc-flow-logs-role"
    }
  )
}

resource "aws_iam_role_policy" "vpc_flow_logs" {
  name = "${local.project_name}-vpc-flow-logs-policy"
  role = aws_iam_role.vpc_flow_logs.id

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
        Resource = "${aws_cloudwatch_log_group.vpc_flow_logs.arn}:*"
      },
    ]
  })
}

#------------------------------------------------------------------------------
# VPC and Foundational Network Components
#------------------------------------------------------------------------------
resource "aws_vpc" "main" {
  cidr_block           = "10.0.0.0/16"
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = merge(
    local.common_tags,
    {
      Name = "${local.project_name}-vpc"
    }
  )
}

resource "aws_internet_gateway" "main" {
  vpc_id = aws_vpc.main.id

  tags = merge(
    local.common_tags,
    {
      Name = "${local.project_name}-igw"
    }
  )
}

#------------------------------------------------------------------------------
# VPC Flow Logs
# CKV_AWS_12: Ensure VPC flow logging is enabled
# CKV2_AWS_11: Ensure VPC Flow Logs are enabled for every VPC
# AVD-AWS-0102: VPC flow logs should be enabled.
#------------------------------------------------------------------------------
resource "aws_flow_log" "main" {
  iam_role_arn         = aws_iam_role.vpc_flow_logs.arn
  log_destination      = aws_cloudwatch_log_group.vpc_flow_logs.arn
  log_destination_type = "cloud-watch-logs"
  traffic_type         = "ALL"
  vpc_id               = aws_vpc.main.id
  max_aggregation_interval = 60 # Recommended for timely security analysis

  destination_options {
    file_format = "plain-text"
    per_hour_partition = true
  }

  tags = merge(
    local.common_tags,
    {
      Name = "${local.project_name}-vpc-flow-log"
    }
  )

  depends_on = [
    aws_iam_role_policy.vpc_flow_logs
  ]
}

#------------------------------------------------------------------------------
# Default Security Group Lockdown
# CKV2_AWS_12: Ensure the default security group of a custom VPC restricts all traffic
# AVD-AWS-0101: Default VPC security group should not allow all traffic
#------------------------------------------------------------------------------
resource "aws_default_security_group" "main" {
  vpc_id = aws_vpc.main.id

  # Explicitly setting ingress and egress to empty lists removes all default rules
  ingress = []
  egress  = []

  tags = merge(
    local.common_tags,
    {
      Name = "${local.project_name}-default-sg-lockdown"
    }
  )
}

#------------------------------------------------------------------------------
# Network ACL - Secure by Default (Deny All)
# CKV_AWS_232: Ensure that the default network ACL is not configured to allow all traffic
# AVD-AWS-0105: A Network ACL should not allow ingress from all ports.
# AVD-AWS-0106: A Network ACL should not allow egress to all ports.
#------------------------------------------------------------------------------
resource "aws_network_acl" "main" {
  vpc_id = aws_vpc.main.id

  # Deny all ingress traffic by default. Add specific allow rules with lower numbers as needed.
  ingress {
    protocol   = "-1" # All protocols
    rule_no    = 100
    action     = "deny"
    cidr_block = "0.0.0.0/0"
    from_port  = 0
    to_port    = 0
  }

  # Deny all egress traffic by default. Add specific allow rules with lower numbers as needed.
  egress {
    protocol   = "-1" # All protocols
    rule_no    = 100
    action     = "deny"
    cidr_block = "0.0.0.0/0"
    from_port  = 0
    to_port    = 0
  }

  tags = merge(
    local.common_tags,
    {
      Name = "${local.project_name}-main-nacl"
    }
  )
}

#------------------------------------------------------------------------------
# Public Subnet, Route Table, and NAT Gateway
#------------------------------------------------------------------------------
resource "aws_subnet" "public_a" {
  vpc_id                  = aws_vpc.main.id
  cidr_block              = "10.0.1.0/24"
  availability_zone       = "${data.aws_region.current.name}a"
  map_public_ip_on_launch = true

  tags = merge(
    local.common_tags,
    {
      Name = "${local.project_name}-public-subnet-a"
    }
  )
}

resource "aws_route_table" "public" {
  vpc_id = aws_vpc.main.id

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.main.id
  }

  tags = merge(
    local.common_tags,
    {
      Name = "${local.project_name}-public-rt"
    }
  )
}

resource "aws_route_table_association" "public_a" {
  subnet_id      = aws_subnet.public_a.id
  route_table_id = aws_route_table.public.id
}

resource "aws_network_acl_association" "public_a" {
  subnet_id      = aws_subnet.public_a.id
  network_acl_id = aws_network_acl.main.id
}

resource "aws_eip" "nat" {
  domain = "vpc"

  tags = merge(
    local.common_tags,
    {
      Name = "${local.project_name}-nat-eip"
    }
  )
}

resource "aws_nat_gateway" "main" {
  allocation_id = aws_eip.nat.id
  subnet_id     = aws_subnet.public_a.id

  tags = merge(
    local.common_tags,
    {
      Name = "${local.project_name}-nat-gw"
    }
  )

  depends_on = [aws_internet_gateway.main]
}


#------------------------------------------------------------------------------
# Private Subnet and Route Table
# CKV_AWS_88: Ensure that EC2 instances do not have a public IP address.
# AVD-AWS-0028: A resource should not be exposed publicly.
# (Setting map_public_ip_on_launch = false helps satisfy this for instances in this subnet)
#------------------------------------------------------------------------------
resource "aws_subnet" "private_a" {
  vpc_id                  = aws_vpc.main.id
  cidr_block              = "10.0.101.0/24"
  availability_zone       = "${data.aws_region.current.name}a"
  map_public_ip_on_launch = false

  tags = merge(
    local.common_tags,
    {
      Name = "${local.project_name}-private-subnet-a"
    }
  )
}

resource "aws_route_table" "private" {
  vpc_id = aws_vpc.main.id

  route {
    cidr_block     = "0.0.0.0/0"
    nat_gateway_id = aws_nat_gateway.main.id
  }

  tags = merge(
    local.common_tags,
    {
      Name = "${local.project_name}-private-rt"
    }
  )
}

resource "aws_route_table_association" "private_a" {
  subnet_id      = aws_subnet.private_a.id
  route_table_id = aws_route_table.private.id
}

resource "aws_network_acl_association" "private_a" {
  subnet_id      = aws_subnet.private_a.id
  network_acl_id = aws_network_acl.main.id
}
