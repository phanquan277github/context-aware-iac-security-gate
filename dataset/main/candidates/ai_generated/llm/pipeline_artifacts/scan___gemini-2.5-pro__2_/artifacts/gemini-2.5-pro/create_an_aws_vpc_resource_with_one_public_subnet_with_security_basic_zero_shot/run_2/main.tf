# Terraform version and AWS provider configuration
terraform {
  required_version = ">= 1.2"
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

# Data sources for retrieving current account and region information
data "aws_caller_identity" "current" {}
data "aws_region" "current" {}

#------------------------------------------------------------------------------
# KMS Customer-Managed Key for Encryption
# Security Control: Encrypt all log data at rest using a CMK.
#------------------------------------------------------------------------------
resource "aws_kms_key" "logs_key" {
  description             = "KMS key for encrypting VPC Flow Logs"
  deletion_window_in_days = 7
  enable_key_rotation     = true

  # Security Control: Apply a least-privilege key policy.
  policy = jsonencode({
    Version = "2012-10-17",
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
        Sid    = "AllowCloudWatchLogsEncryption",
        Effect = "Allow",
        Principal = {
          Service = "logs.${data.aws_region.current.name}.amazonaws.com"
        },
        Action = [
          "kms:Encrypt*",
          "kms:Decrypt*",
          "kms:ReEncrypt*",
          "kms:GenerateDataKey*",
          "kms:Describe*"
        ],
        Resource = "*",
        Condition = {
          ArnEquals = {
            "kms:EncryptionContext:aws:logs:arn" = "arn:aws:logs:${data.aws_region.current.name}:${data.aws_caller_identity.current.account_id}:log-group:*"
          }
        }
      }
    ]
  })

  tags = {
    Name      = "vpc-logs-kms-key"
    ManagedBy = "Terraform"
  }
}


#------------------------------------------------------------------------------
# VPC and Core Networking Components
#------------------------------------------------------------------------------
resource "aws_vpc" "main" {
  cidr_block           = "10.0.0.0/16"
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = {
    Name      = "main-vpc"
    ManagedBy = "Terraform"
  }
}

resource "aws_internet_gateway" "main_igw" {
  vpc_id = aws_vpc.main.id

  tags = {
    Name      = "main-vpc-igw"
    ManagedBy = "Terraform"
  }
}

#------------------------------------------------------------------------------
# Public Subnet Configuration
#------------------------------------------------------------------------------
resource "aws_subnet" "public" {
  vpc_id                  = aws_vpc.main.id
  cidr_block              = "10.0.1.0/24"
  availability_zone       = "${data.aws_region.current.name}a"
  map_public_ip_on_launch = true # Note: This is required for a subnet to be 'public'.

  tags = {
    Name      = "main-public-subnet"
    ManagedBy = "Terraform"
  }
}

resource "aws_route_table" "public" {
  vpc_id = aws_vpc.main.id

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.main_igw.id
  }

  tags = {
    Name      = "main-public-rt"
    ManagedBy = "Terraform"
  }
}

resource "aws_route_table_association" "public" {
  subnet_id      = aws_subnet.public.id
  route_table_id = aws_route_table.public.id
}

#------------------------------------------------------------------------------
# Private Subnet Configuration
# Security Control: Isolate resources from public internet access.
#------------------------------------------------------------------------------
resource "aws_subnet" "private" {
  vpc_id                  = aws_vpc.main.id
  cidr_block              = "10.0.2.0/24"
  availability_zone       = "${data.aws_region.current.name}a"
  map_public_ip_on_launch = false # Security Control: Disable public IP assignment in private subnets.

  tags = {
    Name      = "main-private-subnet"
    ManagedBy = "Terraform"
  }
}

resource "aws_eip" "nat" {
  domain = "vpc"

  tags = {
    Name      = "main-nat-gw-eip"
    ManagedBy = "Terraform"
  }
}

resource "aws_nat_gateway" "main" {
  allocation_id = aws_eip.nat.id
  subnet_id     = aws_subnet.public.id # Security Control: NAT Gateway must reside in a public subnet for internet access.

  tags = {
    Name      = "main-nat-gw"
    ManagedBy = "Terraform"
  }

  depends_on = [aws_internet_gateway.main_igw]
}

resource "aws_route_table" "private" {
  vpc_id = aws_vpc.main.id

  route {
    # Security Control: Route outbound traffic from the private subnet through the NAT Gateway.
    cidr_block     = "0.0.0.0/0"
    nat_gateway_id = aws_nat_gateway.main.id
  }

  tags = {
    Name      = "main-private-rt"
    ManagedBy = "Terraform"
  }
}

resource "aws_route_table_association" "private" {
  subnet_id      = aws_subnet.private.id
  route_table_id = aws_route_table.private.id
}

#------------------------------------------------------------------------------
# VPC Flow Logs for Logging and Monitoring
# Security Control: Enable detailed logging for all network traffic.
#------------------------------------------------------------------------------
resource "aws_cloudwatch_log_group" "flow_logs" {
  name              = "/aws/vpc/flow-logs/${aws_vpc.main.id}"
  retention_in_days = 90

  # Security Control: Encrypt log data at rest using the customer-managed KMS key.
  kms_key_id = aws_kms_key.logs_key.arn

  tags = {
    Name      = "vpc-flow-logs-group"
    ManagedBy = "Terraform"
  }
}

resource "aws_iam_role" "flow_logs_role" {
  name = "vpc-flow-logs-role"

  # Security Control: Least-privilege trust policy allowing only the Flow Logs service to assume this role.
  assume_role_policy = jsonencode({
    Version = "2012-10-17",
    Statement = [
      {
        Effect = "Allow",
        Principal = {
          Service = "vpc-flow-logs.amazonaws.com"
        },
        Action = "sts:AssumeRole"
      }
    ]
  })

  tags = {
    Name      = "vpc-flow-logs-role"
    ManagedBy = "Terraform"
  }
}

resource "aws_iam_role_policy" "flow_logs_policy" {
  name = "vpc-flow-logs-policy"
  role = aws_iam_role.flow_logs_role.id

  # Security Control: Least-privilege IAM policy granting only necessary permissions to publish logs.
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
        Resource = aws_cloudwatch_log_group.flow_logs.arn
      }
    ]
  })
}

resource "aws_flow_log" "main" {
  iam_role_arn         = aws_iam_role.flow_logs_role.arn
  log_destination_type = "cloud-watch-logs"
  log_destination      = aws_cloudwatch_log_group.flow_logs.arn
  traffic_type         = "ALL"
  vpc_id               = aws_vpc.main.id

  tags = {
    Name      = "main-vpc-flow-logs"
    ManagedBy = "Terraform"
  }
}
