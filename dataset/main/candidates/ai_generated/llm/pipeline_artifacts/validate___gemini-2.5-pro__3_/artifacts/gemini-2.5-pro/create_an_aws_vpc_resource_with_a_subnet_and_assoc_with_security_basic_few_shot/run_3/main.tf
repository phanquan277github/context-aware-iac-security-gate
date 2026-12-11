terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 5.0"
    }
  }
}

provider "aws" {
  region = var.aws_region
}

variable "aws_region" {
  description = "The AWS region to deploy resources in."
  type        = string
  default     = "us-east-1"
}

variable "environment" {
  description = "The deployment environment name (e.g., prod, dev)."
  type        = string
  default     = "prod"
}

variable "vpc_cidr_block" {
  description = "The CIDR block for the VPC."
  type        = string
  default     = "10.0.0.0/16"
}

variable "private_subnet_cidr_block" {
  description = "The CIDR block for the private subnet."
  type        = string
  default     = "10.0.1.0/24"
}

variable "management_cidr" {
  description = "The CIDR block for the management network, allowed for SSH access."
  type        = string
}

variable "common_tags" {
  description = "A map of common tags to apply to all resources."
  type        = map(string)
  default = {
    Terraform   = "true"
    Environment = "prod"
  }
}

#------------------------------------------------------------------------------
# VPC and Flow Logging
#------------------------------------------------------------------------------

resource "aws_vpc" "main" {
  cidr_block           = var.vpc_cidr_block
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = merge(
    var.common_tags,
    {
      Name = "${var.environment}-vpc"
    }
  )
}

# IAM Role and Policy for VPC Flow Logs to publish to CloudWatch
resource "aws_iam_role" "flow_logs_role" {
  name = "${var.environment}-vpc-flow-logs-role"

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

  tags = var.common_tags
}

resource "aws_iam_role_policy" "flow_logs_policy" {
  name = "${var.environment}-vpc-flow-logs-policy"
  role = aws_iam_role.flow_logs_role.id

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
        Resource = "*" # Resource must be wildcard for this service-linked policy
      }
    ]
  })
}

# CloudWatch Log Group to store VPC Flow Logs
resource "aws_cloudwatch_log_group" "flow_logs_group" {
  name              = "/aws/vpc-flow-logs/${var.environment}"
  retention_in_days = 90 # Set a retention period for logs

  tags = var.common_tags
}

# VPC Flow Log configuration to capture and log IP traffic
resource "aws_flow_log" "main" {
  iam_role_arn         = aws_iam_role.flow_logs_role.arn
  log_destination      = aws_cloudwatch_log_group.flow_logs_group.arn
  log_destination_type = "cloud-watch-logs"
  traffic_type         = "ALL"
  vpc_id               = aws_vpc.main.id

  # Security Control: Enable detailed VPC flow logging for network monitoring
  tags = merge(
    var.common_tags,
    {
      Name = "${var.environment}-vpc-flow-log"
    }
  )
}

#------------------------------------------------------------------------------
# Subnet and Network ACL
#------------------------------------------------------------------------------

resource "aws_subnet" "private" {
  vpc_id            = aws_vpc.main.id
  cidr_block        = var.private_subnet_cidr_block
  availability_zone = "${var.aws_region}a"

  # Security Control: Ensure instances in this subnet are not assigned public IPs by default
  map_public_ip_on_launch = false

  tags = merge(
    var.common_tags,
    {
      Name = "${var.environment}-private-subnet-1"
    }
  )
}

resource "aws_network_acl" "main" {
  vpc_id = aws_vpc.main.id

  tags = merge(
    var.common_tags,
    {
      Name = "${var.environment}-main-nacl"
    }
  )
}

resource "aws_network_acl_association" "private" {
  network_acl_id = aws_network_acl.main.id
  subnet_id      = aws_subnet.private.id
}

#------------------------------------------------------------------------------
# Network ACL Rules (Least Privilege)
#------------------------------------------------------------------------------

# Security Control: Ingress rules allow only necessary traffic from known sources
resource "aws_network_acl_rule" "allow_ssh_inbound" {
  network_acl_id = aws_network_acl.main.id
  rule_number    = 100
  egress         = false
  protocol       = "tcp" # TCP
  rule_action    = "allow"
  cidr_block     = var.management_cidr
  from_port      = 22
  to_port        = 22
}

resource "aws_network_acl_rule" "allow_ephemeral_inbound" {
  network_acl_id = aws_network_acl.main.id
  rule_number    = 110
  egress         = false
  protocol       = "tcp" # TCP
  rule_action    = "allow"
  cidr_block     = "0.0.0.0/0" # Required for responses to outbound requests
  from_port      = 1024
  to_port        = 65535
}

# Security Control: Egress rules explicitly allow required outbound traffic
resource "aws_network_acl_rule" "allow_http_outbound" {
  network_acl_id = aws_network_acl.main.id
  rule_number    = 100
  egress         = true
  protocol       = "tcp" # TCP
  rule_action    = "allow"
  cidr_block     = "0.0.0.0/0"
  from_port      = 80
  to_port        = 80
}

resource "aws_network_acl_rule" "allow_https_outbound" {
  network_acl_id = aws_network_acl.main.id
  rule_number    = 110
  egress         = true
  protocol       = "tcp" # TCP
  rule_action    = "allow"
  cidr_block     = "0.0.0.0/0"
  from_port      = 443
  to_port        = 443
}

resource "aws_network_acl_rule" "allow_ephemeral_outbound" {
  network_acl_id = aws_network_acl.main.id
  rule_number    = 120
  egress         = true
  protocol       = "tcp" # TCP
  rule_action    = "allow"
  cidr_block     = var.management_cidr
  from_port      = 1024
  to_port        = 65535
}

# Security Control: Explicitly deny all other traffic not allowed above.
# While NACLs have an implicit deny, an explicit rule improves clarity.
resource "aws_network_acl_rule" "deny_all_inbound" {
  network_acl_id = aws_network_acl.main.id
  rule_number    = 32767 # Highest rule number before implicit deny
  egress         = false
  protocol       = "-1" # All protocols
  rule_action    = "deny"
  cidr_block     = "0.0.0.0/0"
  from_port      = 0
  to_port        = 0
}

resource "aws_network_acl_rule" "deny_all_outbound" {
  network_acl_id = aws_network_acl.main.id
  rule_number    = 32767 # Highest rule number before implicit deny
  egress         = true
  protocol       = "-1" # All protocols
  rule_action    = "deny"
  cidr_block     = "0.0.0.0/0"
  from_port      = 0
  to_port        = 0
}
