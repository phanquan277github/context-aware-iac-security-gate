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

locals {
  name   = "secure-vpc-example"
  region = "us-east-1"
  tags = {
    Terraform   = "true"
    Environment = "example"
    Project     = "SecureVPC"
  }
}

#------------------------------------------------------------------------------
# VPC and Core Networking
#------------------------------------------------------------------------------

resource "aws_vpc" "main" {
  cidr_block           = "10.0.0.0/16"
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = merge(
    local.tags,
    {
      Name = "${local.name}-vpc"
    }
  )
}

resource "aws_internet_gateway" "main" {
  vpc_id = aws_vpc.main.id

  tags = merge(
    local.tags,
    {
      Name = "${local.name}-igw"
    }
  )
}

# A public subnet for resources that need outbound internet access via the IGW
resource "aws_subnet" "public" {
  vpc_id                  = aws_vpc.main.id
  cidr_block              = "10.0.1.0/24"
  availability_zone       = "${local.region}a"
  map_public_ip_on_launch = false # Security: Disable automatic public IP assignment. Assign IPs deliberately via EIPs.

  tags = merge(
    local.tags,
    {
      Name = "${local.name}-public-subnet"
    }
  )
}

# A custom route table for the public subnet
resource "aws_route_table" "public" {
  vpc_id = aws_vpc.main.id

  tags = merge(
    local.tags,
    {
      Name = "${local.name}-public-rt"
    }
  )
}

# As requested, directs traffic for a specific CIDR block to the Internet Gateway.
# Security: This is more secure than a default route (0.0.0.0/0) as it limits outbound traffic destinations.
resource "aws_route" "specific_cidr_igw_route" {
  route_table_id         = aws_route_table.public.id
  destination_cidr_block = "52.95.120.0/22" # Example: A specific known external service CIDR
  gateway_id             = aws_internet_gateway.main.id
}

resource "aws_route_table_association" "public" {
  subnet_id      = aws_subnet.public.id
  route_table_id = aws_route_table.public.id
}

#------------------------------------------------------------------------------
# Logging and Monitoring
#------------------------------------------------------------------------------

# CloudWatch Log Group for VPC Flow Logs
resource "aws_cloudwatch_log_group" "vpc_flow_logs" {
  name              = "/aws/vpc-flow-logs/${local.name}"
  retention_in_days = 30 # Security: Set a reasonable retention period for audit purposes.

  tags = local.tags
}

# IAM Role for VPC Flow Logs to publish to CloudWatch
resource "aws_iam_role" "vpc_flow_logs" {
  name               = "${local.name}-vpc-flow-logs-role"
  assume_role_policy = jsonencode({
    Version   = "2012-10-17"
    Statement = [
      {
        Action    = "sts:AssumeRole"
        Effect    = "Allow"
        Sid       = ""
        Principal = {
          Service = "vpc-flow-logs.amazonaws.com"
        }
      },
    ]
  })

  tags = local.tags
}

# Least-privilege IAM Policy for the Flow Logs role
resource "aws_iam_role_policy" "vpc_flow_logs" {
  name = "${local.name}-vpc-flow-logs-policy"
  role = aws_iam_role.vpc_flow_logs.id

  policy = jsonencode({
    Version   = "2012-10-17"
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

# Enable VPC Flow Logs for all traffic
resource "aws_flow_log" "main" {
  iam_role_arn    = aws_iam_role.vpc_flow_logs.arn
  log_destination = aws_cloudwatch_log_group.vpc_flow_logs.arn
  traffic_type    = "ALL"
  vpc_id          = aws_vpc.main.id

  tags = merge(
    local.tags,
    {
      Name = "${local.name}-flow-log"
    }
  )
}

#------------------------------------------------------------------------------
# VPC Security Controls
#------------------------------------------------------------------------------

# Security: Modify the default security group to deny all traffic by default.
# This forces the creation of specific, least-privilege security groups for all resources.
resource "aws_default_security_group" "main" {
  vpc_id = aws_vpc.main.id

  # Deny all ingress traffic by default
  ingress = []

  # Deny all egress traffic by default
  egress = []

  tags = merge(
    local.tags,
    {
      Name = "${local.name}-default-sg"
    }
  )
}

# Security: Create a VPC Gateway Endpoint for S3 to allow private access from within the VPC.
# This prevents traffic to S3 from traversing the public internet.
resource "aws_vpc_endpoint" "s3" {
  vpc_id       = aws_vpc.main.id
  service_name = "com.amazonaws.${local.region}.s3"
  route_table_ids = [
    aws_route_table.public.id
    # Add other private route table IDs here as well
  ]

  tags = merge(
    local.tags,
    {
      Name = "${local.name}-s3-vpce"
    }
  )
}
