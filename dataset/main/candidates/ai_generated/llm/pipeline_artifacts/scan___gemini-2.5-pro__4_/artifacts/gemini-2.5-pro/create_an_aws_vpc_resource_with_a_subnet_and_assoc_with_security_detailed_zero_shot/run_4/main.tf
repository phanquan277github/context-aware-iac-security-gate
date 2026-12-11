terraform {
  required_version = ">= 1.5.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
}

provider "aws" {
  region = "us-east-1" # Specify your desired region

  default_tags {
    tags = {
      ManagedBy   = "Terraform"
      Environment = "Production-Secure"
    }
  }
}

data "aws_caller_identity" "current" {}
data "aws_region" "current" {}

# A Customer Managed Key (CMK) for encrypting logs and other services
# CKV_AWS_7: "Ensure KMS keys have rotation enabled"
# AVD-AWS-0065: "A KMS key is not configured to auto-rotate."
resource "aws_kms_key" "main" {
  description             = "CMK for encrypting shared security resources"
  deletion_window_in_days = 10
  enable_key_rotation     = true
  policy                  = <<POLICY
{
    "Version": "2012-10-17",
    "Id": "kms-key-policy",
    "Statement": [
        {
            "Sid": "Enable IAM User Permissions",
            "Effect": "Allow",
            "Principal": {
                "AWS": "arn:aws:iam::${data.aws_caller_identity.current.account_id}:root"
            },
            "Action": "kms:*",
            "Resource": "*"
        },
        {
            "Sid": "Allow VPC Flow Logs to use the key",
            "Effect": "Allow",
            "Principal": {
                "Service": "logs.${data.aws_region.current.name}.amazonaws.com"
            },
            "Action": [
                "kms:Encrypt*",
                "kms:Decrypt*",
                "kms:ReEncrypt*",
                "kms:GenerateDataKey*",
                "kms:Describe*"
            ],
            "Resource": "*"
        }
    ]
}
POLICY
}

# CloudWatch Log Group for VPC Flow Logs
# CKV_AWS_158: "Ensure CloudWatch log group is encrypted"
# AVD-AWS-0017: "CloudWatch log group is not encrypted."
resource "aws_cloudwatch_log_group" "vpc_flow_logs" {
  name              = "secure-vpc-flow-logs"
  retention_in_days = 90
  kms_key_id        = aws_kms_key.main.arn
}

# IAM Role for VPC Flow Logs to publish to CloudWatch
# AVD-AWS-0057: "Role is missing a trust policy."
resource "aws_iam_role" "vpc_flow_logs" {
  name = "vpc-flow-logs-role"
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
  description = "Allows VPC Flow Logs to publish to CloudWatch Logs."
}

# IAM Policy for the Flow Logs role, following least privilege
# CKV_AWS_61, CKV_AWS_62, CKV_AWS_63, AVD-AWS-0058, AVD-AWS-0062 and others related to wildcards
resource "aws_iam_policy" "vpc_flow_logs" {
  name        = "vpc-flow-logs-policy"
  description = "Allows VPC Flow Logs to create and write to log streams."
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

resource "aws_iam_role_policy_attachment" "vpc_flow_logs" {
  role       = aws_iam_role.vpc_flow_logs.name
  policy_arn = aws_iam_policy.vpc_flow_logs.arn
}

# The Virtual Private Cloud (VPC)
resource "aws_vpc" "main" {
  cidr_block           = "10.0.0.0/16"
  enable_dns_support   = true
  enable_dns_hostnames = true
  instance_tenancy     = "default"
}

# VPC Flow Log configuration
# CKV_AWS_12: "Ensure VPC flow logging is enabled"
# CKV2_AWS_11: "Ensure VPC flow logs are configured for all traffic types"
# AVD-AWS-0102: "VPC flow logs are not enabled."
resource "aws_flow_log" "main" {
  iam_role_arn         = aws_iam_role.vpc_flow_logs.arn
  log_destination_type = "cloud-watch-logs"
  log_group_name       = aws_cloudwatch_log_group.vpc_flow_logs.name
  traffic_type         = "ALL"
  vpc_id               = aws_vpc.main.id
  # Deliver logs every minute for timely analysis
  max_aggregation_interval = 60

  # This ensures the IAM role is fully propagated before the flow log is created.
  depends_on = [aws_iam_role_policy_attachment.vpc_flow_logs]
}

# Restrict the default security group to deny all traffic by default.
# CKV2_AWS_12: "Ensure the default security group of every VPC restricts all traffic"
# AVD-AWS-0104: "A security group rule allows traffic from /0."
resource "aws_default_security_group" "main" {
  vpc_id = aws_vpc.main.id

  # Deny all ingress traffic
  ingress = []

  # Deny all egress traffic
  egress = []

  tags = {
    Name = "default-deny-all"
  }
}

# A secure, private subnet
# CKV_AWS_88: "Ensure Auto Scaling Group does not have public IP addresses."
# AVD-AWS-0130: "Launch configuration assigns a public IP address."
# (The principle applies to subnets as well)
resource "aws_subnet" "private" {
  vpc_id                  = aws_vpc.main.id
  cidr_block              = "10.0.1.0/24"
  availability_zone       = "${data.aws_region.current.name}a"
  map_public_ip_on_launch = false
}

# A secure Network ACL that denies all traffic by default.
# This forces explicit allow rules for any required traffic, adhering to least privilege.
# CKV_AWS_232: "Ensure Network ACLs do not allow ingress from 0.0.0.0/0 to remote server administration ports"
# AVD-AWS-0105: "A network ACL rule allows ingress from all IPs."
resource "aws_network_acl" "main" {
  vpc_id = aws_vpc.main.id

  # Explicitly deny all egress traffic. The implicit deny at the end is a fallback.
  egress = [
    {
      protocol   = "-1" # all protocols
      rule_no    = 100
      action     = "deny"
      cidr_block = "0.0.0.0/0"
      from_port  = 0
      to_port    = 0
    }
  ]

  # Explicitly deny all ingress traffic.
  ingress = [
    {
      protocol   = "-1" # all protocols
      rule_no    = 100
      action     = "deny"
      cidr_block = "0.0.0.0/0"
      from_port  = 0
      to_port    = 0
    }
  ]

  tags = {
    Name = "main-deny-all-nacl"
  }
}

# Associate the secure NACL with the private subnet.
resource "aws_network_acl_association" "private" {
  network_acl_id = aws_network_acl.main.id
  subnet_id      = aws_subnet.private.id
}
