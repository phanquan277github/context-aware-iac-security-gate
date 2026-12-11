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
  region = "us-east-1" # Change to your desired AWS region
}

#------------------------------------------------------------------------------
# VPC and Networking
#------------------------------------------------------------------------------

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

resource "aws_network_acl" "main" {
  vpc_id = aws_vpc.main.id

  # Security: Ingress rule allows specific TCP traffic for HTTP.
  ingress {
    protocol   = "tcp"
    rule_no    = 100
    action     = "allow"
    cidr_block = "10.3.0.0/18"
    from_port  = 80
    to_port    = 80
  }

  # Security: NACLs are stateless, so an explicit ingress rule for return
  # traffic from allowed egress requests is required on ephemeral ports.
  ingress {
    protocol   = "tcp"
    rule_no    = 110
    action     = "allow"
    cidr_block = "10.3.0.0/18"
    from_port  = 1024
    to_port    = 65535
  }

  # Security: Egress rule allows specific TCP traffic for HTTPS.
  egress {
    protocol   = "tcp"
    rule_no    = 100
    action     = "allow"
    cidr_block = "10.3.0.0/18"
    from_port  = 443
    to_port    = 443
  }

  # Security: NACLs are stateless, so an explicit egress rule for return
  # traffic from allowed ingress requests is required on ephemeral ports.
  egress {
    protocol   = "tcp"
    rule_no    = 110
    action     = "allow"
    cidr_block = "10.3.0.0/18"
    from_port  = 1024
    to_port    = 65535
  }

  tags = {
    Name        = "main-nacl"
    Environment = "production"
    ManagedBy   = "Terraform"
  }
}

#------------------------------------------------------------------------------
# Logging and Monitoring for Security
#------------------------------------------------------------------------------

# Security: A CloudWatch Log Group for storing VPC Flow Logs.
resource "aws_cloudwatch_log_group" "vpc_flow_logs" {
  name              = "/aws/vpc-flow-logs/main-vpc-secure"
  retention_in_days = 90 # Security: Set a reasonable retention period for audit and compliance.

  tags = {
    Name        = "main-vpc-flow-logs-group"
    Environment = "production"
    ManagedBy   = "Terraform"
  }
}

# Security: IAM Role for VPC Flow Logs to publish to CloudWatch, following least privilege.
resource "aws_iam_role" "vpc_flow_logs" {
  name = "vpc-flow-logs-role-secure"

  assume_role_policy = jsonencode({
    Version   = "2012-10-17"
    Statement = [
      {
        Action    = "sts:AssumeRole"
        Effect    = "Allow"
        Principal = {
          Service = "vpc-flow-logs.amazonaws.com"
        }
      }
    ]
  })

  tags = {
    Name        = "vpc-flow-logs-role"
    Environment = "production"
    ManagedBy   = "Terraform"
  }
}

# Security: IAM Policy attached to the role, granting necessary permissions.
resource "aws_iam_role_policy" "vpc_flow_logs" {
  name = "vpc-flow-logs-policy-secure"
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
        Resource = aws_cloudwatch_log_group.vpc_flow_logs.arn
      }
    ]
  })
}

# Security: VPC Flow Log resource to capture all IP traffic for monitoring and threat detection.
resource "aws_flow_log" "main" {
  iam_role_arn         = aws_iam_role.vpc_flow_logs.arn
  log_destination      = aws_cloudwatch_log_group.vpc_flow_logs.arn
  log_destination_type = "cloudwatch-logs"
  traffic_type         = "ALL"
  vpc_id               = aws_vpc.main.id
  log_format           = "$${version} $${account-id} $${interface-id} $${srcaddr} $${dstaddr} $${srcport} $${dstport} $${protocol} $${packets} $${bytes} $${start} $${end} $${action} $${log-status}"

  # Security: Ensure the IAM role and policy are created before the flow log.
  depends_on = [aws_iam_role_policy.vpc_flow_logs]

  tags = {
    Name        = "main-vpc-flow-log"
    Environment = "production"
    ManagedBy   = "Terraform"
  }
}
