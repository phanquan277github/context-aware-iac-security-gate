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

locals {
  project_name = "secure-vpc-project"
  vpc_cidr     = "10.0.0.0/16"
}

data "aws_caller_identity" "current" {}
data "aws_region" "current" {}
data "aws_availability_zones" "available" {
  state = "available"
}

#------------------------------------------------------------------------------
# KMS Key, CloudWatch Log Group, and IAM Role for VPC Flow Logs
# CKV_AWS_7, CKV_AWS_33, CKV_AWS_84, CKV_AWS_158
#------------------------------------------------------------------------------

resource "aws_kms_key" "flow_logs_key" {
  description             = "KMS key for encrypting VPC flow logs"
  deletion_window_in_days = 10
  enable_key_rotation     = true
  tags = {
    Name = "${local.project_name}-flow-logs-key"
  }
}

resource "aws_kms_alias" "flow_logs_key_alias" {
  name          = "alias/${local.project_name}-flow-logs-key"
  target_key_id = aws_kms_key.flow_logs_key.key_id
}

resource "aws_kms_key_policy" "flow_logs_key_policy" {
  key_id = aws_kms_key.flow_logs_key.id
  policy = jsonencode({
    Version = "2012-10-17"
    Id      = "flow-logs-kms-policy"
    Statement = [
      {
        Sid    = "Enable IAM User Permissions"
        Effect = "Allow"
        Principal = {
          AWS = "arn:aws:iam::${data.aws_caller_identity.current.account_id}:root"
        }
        Action   = "kms:*"
        Resource = "*"
      },
      {
        Sid    = "Allow CloudWatch Logs to use the key"
        Effect = "Allow"
        Principal = {
          Service = "logs.${data.aws_region.current.name}.amazonaws.com"
        }
        Action = [
          "kms:Encrypt*",
          "kms:Decrypt*",
          "kms:ReEncrypt*",
          "kms:GenerateDataKey*",
          "kms:Describe*"
        ]
        Resource = "*"
        Condition = {
          ArnEquals = {
            "kms:EncryptionContext:aws:logs:log-group-arn" = "arn:aws:logs:${data.aws_region.current.name}:${data.aws_caller_identity.current.account_id}:log-group:${local.project_name}-vpc-flow-logs"
          }
        }
      }
    ]
  })
}

resource "aws_cloudwatch_log_group" "vpc_flow_logs" {
  name              = "${local.project_name}-vpc-flow-logs"
  retention_in_days = 90
  kms_key_id        = aws_kms_key.flow_logs_key.arn

  tags = {
    Name = "${local.project_name}-vpc-flow-logs"
  }
}

resource "aws_iam_role" "flow_logs_role" {
  name = "${local.project_name}-flow-logs-role"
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
    Name = "${local.project_name}-flow-logs-role"
  }
}

resource "aws_iam_role_policy" "flow_logs_policy" {
  name = "${local.project_name}-flow-logs-policy"
  role = aws_iam_role.flow_logs_role.id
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
      }
    ]
  })
}

#------------------------------------------------------------------------------
# VPC and Core Networking
# CKV_AWS_119, CKV_AWS_283, CKV_AWS_284
#------------------------------------------------------------------------------

resource "aws_vpc" "main" {
  cidr_block           = local.vpc_cidr
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = {
    Name = "${local.project_name}-vpc"
  }
}

resource "aws_flow_log" "main_vpc_flow_log" {
  log_destination      = aws_cloudwatch_log_group.vpc_flow_logs.arn
  log_destination_type = "cloud-watch-logs"
  iam_role_arn         = aws_iam_role.flow_logs_role.arn
  traffic_type         = "ALL"
  vpc_id               = aws_vpc.main.id

  tags = {
    Name = "${local.project_name}-vpc-flow-log"
  }
}

resource "aws_internet_gateway" "gw" {
  vpc_id = aws_vpc.main.id

  tags = {
    Name = "${local.project_name}-igw"
  }
}

#------------------------------------------------------------------------------
# Subnets and Routing
# CKV_AWS_130, CKV2_AWS_19
#------------------------------------------------------------------------------

resource "aws_subnet" "public" {
  vpc_id                  = aws_vpc.main.id
  cidr_block              = cidrsubnet(local.vpc_cidr, 8, 1)
  availability_zone       = data.aws_availability_zones.available.names[0]
  map_public_ip_on_launch = false

  tags = {
    Name = "${local.project_name}-public-subnet"
  }
}

resource "aws_subnet" "private" {
  vpc_id                  = aws_vpc.main.id
  cidr_block              = cidrsubnet(local.vpc_cidr, 8, 2)
  availability_zone       = data.aws_availability_zones.available.names[1]
  map_public_ip_on_launch = false

  tags = {
    Name = "${local.project_name}-private-subnet"
  }
}

resource "aws_eip" "nat" {
  domain = "vpc"
  tags = {
    Name = "${local.project_name}-nat-eip"
  }
  depends_on = [aws_internet_gateway.gw]
}

resource "aws_nat_gateway" "nat" {
  allocation_id = aws_eip.nat.id
  subnet_id     = aws_subnet.public.id

  tags = {
    Name = "${local.project_name}-nat-gateway"
  }
  depends_on = [aws_internet_gateway.gw]
}

resource "aws_route_table" "public" {
  vpc_id = aws_vpc.main.id

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.gw.id
  }

  tags = {
    Name = "${local.project_name}-public-rt"
  }
}

resource "aws_route_table" "private" {
  vpc_id = aws_vpc.main.id

  route {
    cidr_block     = "0.0.0.0/0"
    nat_gateway_id = aws_nat_gateway.nat.id
  }

  tags = {
    Name = "${local.project_name}-private-rt"
  }
}

resource "aws_route_table_association" "public" {
  subnet_id      = aws_subnet.public.id
  route_table_id = aws_route_table.public.id
}

resource "aws_route_table_association" "private" {
  subnet_id      = aws_subnet.private.id
  route_table_id = aws_route_table.private.id
}

#------------------------------------------------------------------------------
# Network ACLs and Security Groups
# CKV2_AWS_1, CKV_AWS_23, CKV_AWS_24, CKV_AWS_260, CKV2_AWS_12, AVD-AWS-0104
#------------------------------------------------------------------------------

resource "aws_network_acl" "main" {
  vpc_id     = aws_vpc.main.id
  subnet_ids = [aws_subnet.public.id, aws_subnet.private.id]

  # Ingress rules
  ingress {
    protocol   = "tcp"
    rule_no    = 100
    action     = "allow"
    cidr_block = "0.0.0.0/0"
    from_port  = 443
    to_port    = 443
  }
  ingress {
    protocol   = "tcp"
    rule_no    = 110
    action     = "allow"
    cidr_block = "0.0.0.0/0"
    from_port  = 80
    to_port    = 80
  }
  ingress {
    protocol   = "tcp"
    rule_no    = 200
    action     = "allow"
    cidr_block = "0.0.0.0/0"
    from_port  = 1024
    to_port    = 65535
  }

  # Egress rules
  egress {
    protocol   = "-1" # All protocols
    rule_no    = 100
    action     = "allow"
    cidr_block = "0.0.0.0/0"
    from_port  = 0
    to_port    = 0
  }

  tags = {
    Name = "${local.project_name}-main-nacl"
  }
}

resource "aws_security_group" "internal_restricted" {
  name        = "${local.project_name}-internal-restricted"
  description = "Secure security group with no ingress and no egress rules by default."
  vpc_id      = aws_vpc.main.id

  # No ingress rules defined, defaults to deny all.
  ingress = []

  # No egress rules defined, removing the default allow all.
  egress = []

  tags = {
    Name = "${local.project_name}-internal-restricted-sg"
  }
}
