# Terraform configuration block with version constraints for stability
terraform {
  required_version = ">= 1.3.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 5.0"
    }
  }
}

# AWS Provider configuration
provider "aws" {
  region = "us-east-1" # Specify your desired AWS region
}

# Main VPC for the application infrastructure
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

# CloudWatch Log Group for VPC Flow Logs to meet monitoring requirements
resource "aws_cloudwatch_log_group" "vpc_flow_logs" {
  name              = "/aws/vpcflowlogs/main-vpc-flow-logs"
  retention_in_days = 30 # Set a data retention policy

  tags = {
    Name        = "main-vpc-flow-logs"
    Environment = "production"
    ManagedBy   = "Terraform"
  }
}

# IAM Role for VPC Flow Logs service to publish logs to CloudWatch
resource "aws_iam_role" "vpc_flow_logs" {
  name = "vpc-flow-logs-role"

  # Trust policy allowing the VPC Flow Logs service to assume this role
  assume_role_policy = jsonencode({
    Version   = "2012-10-17"
    Statement = [
      {
        Action    = "sts:AssumeRole"
        Effect    = "Allow"
        Principal = {
          Service = "vpc-flow-logs.amazonaws.com"
        }
      },
    ]
  })

  tags = {
    Name        = "vpc-flow-logs-role"
    Environment = "production"
    ManagedBy   = "Terraform"
  }
}

# IAM Policy attached to the role to grant necessary permissions
resource "aws_iam_role_policy" "vpc_flow_logs" {
  name = "vpc-flow-logs-policy"
  role = aws_iam_role.vpc_flow_logs.id

  # Least-privilege policy for writing flow logs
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
      },
    ]
  })
}

# VPC Flow Log configuration to enable traffic logging for the entire VPC
resource "aws_flow_log" "main" {
  iam_role_arn    = aws_iam_role.vpc_flow_logs.arn
  log_destination = aws_cloudwatch_log_group.vpc_flow_logs.arn
  traffic_type    = "ALL"
  vpc_id          = aws_vpc.main.id

  # Ensure the IAM role and policy are created before the flow log
  depends_on = [aws_iam_role_policy.vpc_flow_logs]

  tags = {
    Name        = "main-vpc-flow-log"
    Environment = "production"
    ManagedBy   = "Terraform"
  }
}

# Network ACL for fine-grained, stateless traffic control
resource "aws_network_acl" "main" {
  vpc_id = aws_vpc.main.id

  # Ingress rule: Allow inbound TCP traffic on port 80 from a specific CIDR
  # This follows the principle of least privilege by not allowing all traffic.
  ingress {
    protocol   = "tcp"
    rule_no    = 100
    action     = "allow"
    cidr_block = "10.3.0.0/18"
    from_port  = 80
    to_port    = 80
  }

  # Egress rule: Allow outbound TCP traffic on port 443 to a specific CIDR
  # This secures outbound connections to known destinations only.
  egress {
    protocol   = "tcp"
    rule_no    = 100
    action     = "allow"
    cidr_block = "10.3.0.0/18"
    from_port  = 443
    to_port    = 443
  }

  # Note: Network ACLs are stateless. By default, all traffic not explicitly
  # allowed by these rules will be denied by the implicit deny rule.

  tags = {
    Name        = "main-nacl"
    Environment = "production"
    ManagedBy   = "Terraform"
  }
}
