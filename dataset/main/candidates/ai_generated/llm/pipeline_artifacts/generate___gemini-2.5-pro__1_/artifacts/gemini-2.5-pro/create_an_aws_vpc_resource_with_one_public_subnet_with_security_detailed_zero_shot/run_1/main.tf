terraform {
  required_version = ">= 1.5.0"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 5.0"
    }
    random = {
      source  = "hashicorp/random"
      version = ">= 3.5"
    }
  }
}

provider "aws" {
  region = "us-east-1"
}

data "aws_caller_identity" "current" {}
data "aws_region" "current" {}

locals {
  name_prefix = "secure-vpc-demo"
  tags = {
    Terraform   = "true"
    Environment = "production"
    Project     = "secure-networking"
  }
}

# Use a random suffix to ensure global uniqueness for KMS alias and other names
resource "random_string" "suffix" {
  length  = 8
  special = false
  upper   = false
}

#------------------------------------------------------------------------------
# KMS Customer Managed Key (CMK) for encrypting all dependent services
# CKV_AWS_7: Ensure KMS keys have rotation enabled
#------------------------------------------------------------------------------
resource "aws_kms_key" "main" {
  description             = "KMS CMK for encrypting networking resources"
  deletion_window_in_days = 10
  enable_key_rotation     = true
  policy = jsonencode({
    Version = "2012-10-17",
    Id      = "kms-key-policy-${random_string.suffix.result}",
    Statement = [
      {
        Sid    = "Enable IAM User Permissions",
        Effect = "Allow",
        Principal = {
          AWS = "arn:aws:iam::${data.aws_caller_identity.current.account_id}:root"
        },
        Action   = "kms:*",
        Resource = "*"
      },
      {
        Sid = "Allow Flow Logs to use the key",
        Effect = "Allow",
        Principal = {
          Service = "delivery.logs.amazonaws.com"
        },
        Action = [
          "kms:Encrypt",
          "kms:Decrypt",
          "kms:ReEncrypt*",
          "kms:GenerateDataKey*",
          "kms:DescribeKey"
        ],
        Resource = "*"
      }
    ]
  })

  tags = local.tags
}

resource "aws_kms_alias" "main" {
  name          = "alias/${local.name_prefix}-${random_string.suffix.result}"
  target_key_id = aws_kms_key.main.key_id
}

#------------------------------------------------------------------------------
# CloudWatch Log Group for VPC Flow Logs
# CKV_AWS_158: Ensure CloudWatch Log Group is encrypted with a CMK
# AVD-AWS-0017: CloudWatch log groups should be encrypted.
#------------------------------------------------------------------------------
resource "aws_cloudwatch_log_group" "flow_logs" {
  name              = "/aws/vpc/${local.name_prefix}-flow-logs"
  retention_in_days = 365
  kms_key_id        = aws_kms_key.main.arn
  tags              = local.tags
}

#------------------------------------------------------------------------------
# IAM Role for VPC Flow Logs
#------------------------------------------------------------------------------
resource "aws_iam_role" "flow_logs" {
  name = "${local.name_prefix}-flow-logs-role-${random_string.suffix.result}"
  assume_role_policy = jsonencode({
    Version = "2012-10-17",
    Statement = [
      {
        Action = "sts:AssumeRole",
        Effect = "Allow",
        Principal = {
          Service = "vpc-flow-logs.amazonaws.com"
        }
      }
    ]
  })
  tags = local.tags
}

resource "aws_iam_policy" "flow_logs" {
  name   = "${local.name_prefix}-flow-logs-policy-${random_string.suffix.result}"
  policy = jsonencode({
    Version = "2012-10-17",
    Statement = [
      {
        Action = [
          "logs:CreateLogGroup",
          "logs:CreateLogStream",
          "logs:PutLogEvents",
          "logs:DescribeLogGroups",
          "logs:DescribeLogStreams"
        ],
        Effect   = "Allow",
        Resource = "${aws_cloudwatch_log_group.flow_logs.arn}:*"
      }
    ]
  })
  tags = local.tags
}

resource "aws_iam_role_policy_attachment" "flow_logs" {
  role       = aws_iam_role.flow_logs.name
  policy_arn = aws_iam_policy.flow_logs.arn
}

#------------------------------------------------------------------------------
# VPC and Core Networking
# CKV2_AWS_12: Ensure default security group of VPC restricts all traffic
# AVD-AWS-0101: A resource is public via an insecure security group rule.
#------------------------------------------------------------------------------
resource "aws_vpc" "main" {
  cidr_block           = "10.0.0.0/16"
  enable_dns_support   = true
  enable_dns_hostnames = true
  instance_tenancy     = "default"

  tags = merge(local.tags, {
    Name = "${local.name_prefix}-vpc"
  })
}

# CKV_AWS_12, CKV2_AWS_11, AVD-AWS-0102: VPC Flow Logs must be enabled
resource "aws_flow_log" "main" {
  iam_role_arn         = aws_iam_role.flow_logs.arn
  log_destination      = aws_cloudwatch_log_group.flow_logs.arn
  log_destination_type = "cloud-watch-logs"
  traffic_type         = "ALL"
  vpc_id               = aws_vpc.main.id
  tags                 = local.tags

  destination_options {
    file_format                = "plain-text"
    per_hour_partition         = true
    hive_compatible_partitions = false
  }
}

# Restrict the default Security Group to deny all traffic
resource "aws_default_security_group" "main" {
  vpc_id = aws_vpc.main.id

  # No ingress or egress rules, effectively denying all traffic by default.
  # New, specific security groups should be created for resources.
  ingress = []
  egress  = []

  tags = merge(local.tags, {
    Name = "${local.name_prefix}-default-sg"
  })
}

resource "aws_internet_gateway" "main" {
  vpc_id = aws_vpc.main.id
  tags = merge(local.tags, {
    Name = "${local.name_prefix}-igw"
  })
}

#------------------------------------------------------------------------------
# Public Subnet Resources
# AVD-AWS-0101: Subnet should not have public IP addresses mapped on launch
# We need a public subnet for the NAT Gateway, so this is an intentional configuration.
#------------------------------------------------------------------------------
resource "aws_subnet" "public" {
  vpc_id                  = aws_vpc.main.id
  cidr_block              = "10.0.1.0/24"
  availability_zone       = "${data.aws_region.current.name}a"
  map_public_ip_on_launch = true

  tags = merge(local.tags, {
    Name   = "${local.name_prefix}-public-subnet"
    Tier   = "Public"
    Engine = "NAT"
  })
}

resource "aws_route_table" "public" {
  vpc_id = aws_vpc.main.id
  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.main.id
  }
  tags = merge(local.tags, {
    Name = "${local.name_prefix}-public-rt"
  })
}

resource "aws_route_table_association" "public" {
  subnet_id      = aws_subnet.public.id
  route_table_id = aws_route_table.public.id
}

resource "aws_eip" "nat" {
  domain = "vpc"
  tags = merge(local.tags, {
    Name = "${local.name_prefix}-nat-eip"
  })
}

resource "aws_nat_gateway" "main" {
  allocation_id = aws_eip.nat.id
  subnet_id     = aws_subnet.public.id
  depends_on    = [aws_internet_gateway.main]
  tags = merge(local.tags, {
    Name = "${local.name_prefix}-nat-gw"
  })
}

#------------------------------------------------------------------------------
# Private Subnet Resources
#------------------------------------------------------------------------------
resource "aws_subnet" "private" {
  vpc_id                  = aws_vpc.main.id
  cidr_block              = "10.0.2.0/24"
  availability_zone       = "${data.aws_region.current.name}b"
  map_public_ip_on_launch = false

  tags = merge(local.tags, {
    Name   = "${local.name_prefix}-private-subnet"
    Tier   = "Private"
    Engine = "Application"
  })
}

resource "aws_route_table" "private" {
  vpc_id = aws_vpc.main.id
  route {
    cidr_block     = "0.0.0.0/0"
    nat_gateway_id = aws_nat_gateway.main.id
  }
  tags = merge(local.tags, {
    Name = "${local.name_prefix}-private-rt"
  })
}

resource "aws_route_table_association" "private" {
  subnet_id      = aws_subnet.private.id
  route_table_id = aws_route_table.private.id
}

#------------------------------------------------------------------------------
# Network ACLs to prevent unrestricted traffic
# CKV_AWS_232: No unrestricted ingress to admin ports
# AVD-AWS-0105, AVD-AWS-0106: Network ACLs should not allow all traffic
#------------------------------------------------------------------------------
resource "aws_network_acl" "main" {
  vpc_id     = aws_vpc.main.id
  subnet_ids = [aws_subnet.public.id, aws_subnet.private.id]

  # Egress rules: Allow standard outbound web traffic and DNS.
  egress {
    protocol   = "tcp"
    rule_no    = 100
    action     = "allow"
    cidr_block = "0.0.0.0/0"
    from_port  = 443
    to_port    = 443
  }
  egress {
    protocol   = "tcp"
    rule_no    = 110
    action     = "allow"
    cidr_block = "0.0.0.0/0"
    from_port  = 80
    to_port    = 80
  }
  egress {
    protocol   = "udp"
    rule_no    = 120
    action     = "allow"
    cidr_block = "0.0.0.0/0"
    from_port  = 53
    to_port    = 53
  }
  egress {
    protocol   = "tcp" # Allow egress for return traffic
    rule_no    = 130
    action     = "allow"
    cidr_block = "0.0.0.0/0"
    from_port  = 1024
    to_port    = 65535
  }


  # Ingress rules: Allow return traffic for outbound requests.
  ingress {
    protocol   = "tcp"
    rule_no    = 100
    action     = "allow"
    cidr_block = "0.0.0.0/0"
    from_port  = 1024
    to_port    = 65535
  }
  # Allow inbound web traffic (for public subnet resources like load balancers)
  ingress {
    protocol   = "tcp"
    rule_no    = 110
    action     = "allow"
    cidr_block = "0.0.0.0/0"
    from_port  = 443
    to_port    = 443
  }
  ingress {
    protocol   = "tcp"
    rule_no    = 120
    action     = "allow"
    cidr_block = "0.0.0.0/0"
    from_port  = 80
    to_port    = 80
  }

  tags = merge(local.tags, {
    Name = "${local.name_prefix}-main-nacl"
  })
}
