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

# KMS Key for encrypting CloudWatch Logs for VPC Flow Logs
# CKV_AWS_7: "Ensure KMS Key is configured to auto-rotate"
# CKV_AWS_33: "Ensure KMS key policy is not overly permissive"
# CKV_AWS_158: "Ensure CloudWatch log groups are encrypted"
resource "aws_kms_key" "vpc_flow_logs_key" {
  description             = "KMS key for encrypting VPC Flow Logs"
  deletion_window_in_days = 10
  enable_key_rotation     = true
  tags = {
    Name = "vpc-flow-logs-key"
  }
}

data "aws_iam_policy_document" "vpc_flow_logs_kms_policy" {
  statement {
    sid    = "Allow log delivery service to use the key"
    effect = "Allow"
    principals {
      type        = "Service"
      identifiers = ["delivery.logs.amazonaws.com"]
    }
    actions = [
      "kms:Encrypt",
      "kms:Decrypt",
      "kms:ReEncrypt*",
      "kms:GenerateDataKey*",
      "kms:DescribeKey"
    ]
    resources = ["*"]
    condition {
      test     = "ArnEquals"
      variable = "kms:EncryptionContext:aws:logs:arn"
      values   = ["arn:aws:logs:${data.aws_region.current.name}:${data.aws_caller_identity.current.account_id}:log-group:*"]
    }
  }

  statement {
    sid    = "Enable IAM User Permissions"
    effect = "Allow"
    principals {
      type        = "AWS"
      identifiers = ["arn:aws:iam::${data.aws_caller_identity.current.account_id}:root"]
    }
    actions   = ["kms:*"]
    resources = ["*"]
  }
}

resource "aws_kms_key_policy" "vpc_flow_logs_key" {
  key_id = aws_kms_key.vpc_flow_logs_key.id
  policy = data.aws_iam_policy_document.vpc_flow_logs_kms_policy.json
}

# CloudWatch Log Group for VPC Flow Logs
# CKV_AWS_84: "Ensure CloudWatch log groups have a retention policy"
# CKV_AWS_158: "Ensure CloudWatch log groups are encrypted"
resource "aws_cloudwatch_log_group" "vpc_flow_logs" {
  name              = "secure-vpc-flow-logs"
  retention_in_days = 90
  kms_key_id        = aws_kms_key.vpc_flow_logs_key.arn
  tags = {
    Name = "secure-vpc-flow-logs"
  }
}

# IAM Role and Policy for VPC Flow Logs
# CKV_AWS_290, CKV_AWS_355: "Ensure IAM policies does not allow credentials exposure"
data "aws_iam_policy_document" "vpc_flow_logs_assume_role" {
  statement {
    effect  = "Allow"
    actions = ["sts:AssumeRole"]
    principals {
      type        = "Service"
      identifiers = ["vpc-flow-logs.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "vpc_flow_logs" {
  name               = "vpc-flow-logs-role"
  assume_role_policy = data.aws_iam_policy_document.vpc_flow_logs_assume_role.json
  description        = "IAM Role for VPC Flow Logs to publish to CloudWatch Logs"
}

data "aws_iam_policy_document" "vpc_flow_logs_policy" {
  statement {
    effect = "Allow"
    actions = [
      "logs:CreateLogGroup",
      "logs:CreateLogStream",
      "logs:PutLogEvents",
      "logs:DescribeLogGroups",
      "logs:DescribeLogStreams"
    ]
    resources = [aws_cloudwatch_log_group.vpc_flow_logs.arn]
  }
}

resource "aws_iam_role_policy" "vpc_flow_logs" {
  name   = "vpc-flow-logs-policy"
  role   = aws_iam_role.vpc_flow_logs.id
  policy = data.aws_iam_policy_document.vpc_flow_logs_policy.json
}

# Data sources for current region and account ID
data "aws_caller_identity" "current" {}
data "aws_region" "current" {}

# Main VPC with IPv6 support
resource "aws_vpc" "main" {
  cidr_block                       = "10.0.0.0/16"
  assign_generated_ipv6_cidr_block = true
  enable_dns_support               = true
  enable_dns_hostnames             = true
  tags = {
    Name = "secure-main-vpc"
  }
}

# VPC Flow Logs Resource
# CKV_AWS_66: "Ensure VPC flow logging is enabled"
# AVD-AWS-0112: "VPC flow logging should be enabled"
resource "aws_flow_log" "main" {
  iam_role_arn         = aws_iam_role.vpc_flow_logs.arn
  log_destination      = aws_cloudwatch_log_group.vpc_flow_logs.arn
  log_destination_type = "cloud-watch-logs"
  traffic_type         = "ALL"
  vpc_id               = aws_vpc.main.id
  tags = {
    Name = "secure-vpc-flow-log"
  }
}

# Egress-Only Internet Gateway for IPv6 outbound traffic
resource "aws_egress_only_internet_gateway" "main" {
  vpc_id = aws_vpc.main.id
  tags = {
    Name = "secure-egress-only-igw"
  }
}

# Private Subnet for egress-only traffic
# CKV_AWS_130: "Ensure that Subnet does not have map_public_ip_on_launch set to true"
# AVD-AWS-0164: "Subnet should not have map_public_ip_on_launch set to true"
resource "aws_subnet" "private" {
  vpc_id                              = aws_vpc.main.id
  cidr_block                          = "10.0.1.0/24"
  map_public_ip_on_launch             = false
  assign_ipv6_address_on_creation     = true
  ipv6_cidr_block                     = cidrsubnet(aws_vpc.main.ipv6_cidr_block, 8, 1)
  availability_zone                   = "${data.aws_region.current.name}a"
  private_dns_hostname_type_on_launch = "ip-name"
  tags = {
    Name = "secure-private-subnet-a"
  }
}

# Route Table for the private subnet
resource "aws_route_table" "private" {
  vpc_id = aws_vpc.main.id
  route {
    ipv6_cidr_block                = "::/0"
    egress_only_gateway_id         = aws_egress_only_internet_gateway.main.id
    destination_prefix_list_id     = null
    gateway_id                     = null
    instance_id                    = null
    nat_gateway_id                 = null
    network_interface_id           = null
    transit_gateway_id             = null
    vpc_endpoint_id                = null
    vpc_peering_connection_id      = null
    carrier_gateway_id             = null
    core_network_arn               = null
    local_gateway_id               = null
    cidr_block                     = null
    source_prefix_list_id          = null
    managed_prefix_list_id         = null
    transit_gateway_managed_by_arn = null
  }
  tags = {
    Name = "secure-private-route-table"
  }
}

# Associate the private route table with the private subnet
resource "aws_route_table_association" "private" {
  subnet_id      = aws_subnet.private.id
  route_table_id = aws_route_table.private.id
}

# Secure default security group by removing all rules
# CKV2_AWS_12: "Ensure no security groups allow ingress from 0.0.0.0/0 to remote server administration ports"
# AVD-AWS-0178: "Default security group should not have any rules"
resource "aws_default_security_group" "default" {
  vpc_id = aws_vpc.main.id

  # No ingress rules
  ingress = []

  # No egress rules
  egress = []

  tags = {
    Name = "secure-default-sg"
  }
}

# Custom Network ACL for the private subnet
# CKV2_AWS_1: "Ensure that NACL rules do not allow ingress from 0.0.0.0/0 to remote server administration ports"
resource "aws_network_acl" "private" {
  vpc_id     = aws_vpc.main.id
  subnet_ids = [aws_subnet.private.id]

  # Allow inbound IPv4 responses on ephemeral ports
  ingress {
    protocol   = "tcp"
    rule_no    = 100
    action     = "allow"
    cidr_block = "0.0.0.0/0"
    from_port  = 1024
    to_port    = 65535
  }

  # Allow inbound IPv6 responses on ephemeral ports
  ingress {
    protocol       = "tcp"
    rule_no        = 110
    action         = "allow"
    ipv6_cidr_block = "::/0"
    from_port      = 1024
    to_port        = 65535
  }

  # Allow all outbound IPv4 traffic
  egress {
    protocol   = "-1"
    rule_no    = 100
    action     = "allow"
    cidr_block = "0.0.0.0/0"
    from_port  = 0
    to_port    = 0
  }

  # Allow all outbound IPv6 traffic
  egress {
    protocol        = "-1"
    rule_no         = 110
    action          = "allow"
    ipv6_cidr_block = "::/0"
    from_port       = 0
    to_port         = 0
  }

  tags = {
    Name = "secure-private-nacl"
  }
}
