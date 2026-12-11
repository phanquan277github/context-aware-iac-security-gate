# Provider configuration for AWS
provider "aws" {
  region = "us-east-1" # Specify your desired AWS region
}

# Variables for customization
variable "vpc_cidr" {
  description = "The CIDR block for the VPC."
  type        = string
  default     = "10.0.0.0/16"
}

variable "environment" {
  description = "The deployment environment name (e.g., prod, dev)."
  type        = string
  default     = "secure-prod"
}

# --- VPC Resource ---
# Creates a Virtual Private Cloud (VPC) to provide an isolated network environment.
resource "aws_vpc" "main" {
  cidr_block = var.vpc_cidr

  # Security Control: Enable native IPv6 support for the VPC.
  assign_generated_ipv6_cidr_block = true

  # Best Practice: Enable DNS resolution and hostnames within the VPC.
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = {
    Name        = "${var.environment}-vpc"
    Environment = var.environment
  }
}

# --- VPC Flow Logs for Network Monitoring ---

# Security Control (Logging): Create a CloudWatch Log Group to store VPC Flow Logs.
# Logs are encrypted at rest by default in CloudWatch.
resource "aws_cloudwatch_log_group" "vpc_flow_logs" {
  name              = "/aws/vpc-flow-logs/${var.environment}"
  retention_in_days = 90 # Set a log retention period according to compliance needs.

  tags = {
    Name        = "${var.environment}-vpc-flow-logs-lg"
    Environment = var.environment
  }
}

# Security Control (Access Control): IAM Role for VPC Flow Logs with least-privilege.
# This role allows the VPC Flow Logs service to write logs to CloudWatch.
resource "aws_iam_role" "vpc_flow_logs_role" {
  name = "${var.environment}-vpc-flow-logs-role"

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
      }
    ]
  })

  tags = {
    Name        = "${var.environment}-vpc-flow-logs-role"
    Environment = var.environment
  }
}

# Security Control (Access Control): IAM Policy defining permissions for the flow logs role.
# Adheres to least-privilege by only granting necessary permissions to a specific log group.
data "aws_iam_policy_document" "vpc_flow_logs_policy" {
  statement {
    actions = [
      "logs:CreateLogGroup",
      "logs:CreateLogStream",
      "logs:PutLogEvents",
      "logs:DescribeLogGroups",
      "logs:DescribeLogStreams",
    ]
    effect    = "Allow"
    resources = [aws_cloudwatch_log_group.vpc_flow_logs.arn]
  }
}

resource "aws_iam_policy" "vpc_flow_logs_policy" {
  name   = "${var.environment}-vpc-flow-logs-policy"
  policy = data.aws_iam_policy_document.vpc_flow_logs_policy.json
}

# Security Control (Access Control): Attach the least-privilege policy to the IAM role.
resource "aws_iam_role_policy_attachment" "vpc_flow_logs_attachment" {
  role       = aws_iam_role.vpc_flow_logs_role.name
  policy_arn = aws_iam_policy.vpc_flow_logs_policy.arn
}

# Security Control (Logging): Enable VPC Flow Logs for the entire VPC.
# This captures all IP traffic information for network monitoring and security analysis.
resource "aws_flow_log" "main" {
  iam_role_arn    = aws_iam_role.vpc_flow_logs_role.arn
  log_destination = aws_cloudwatch_log_group.vpc_flow_logs.arn
  traffic_type    = "ALL"
  vpc_id          = aws_vpc.main.id

  # Use a detailed log format for comprehensive data capture.
  log_format = "$${version} $${account-id} $${interface-id} $${srcaddr} $${dstaddr} $${srcport} $${dstport} $${protocol} $${packets} $${bytes} $${start} $${end} $${action} $${log-status} $${vpc-id} $${subnet-id} $${instance-id} $${tcp-flags} $${type} $${pkt-srcaddr} $${pkt-dstaddr}"

  tags = {
    Name        = "${var.environment}-vpc-flow-log"
    Environment = var.environment
  }
}
