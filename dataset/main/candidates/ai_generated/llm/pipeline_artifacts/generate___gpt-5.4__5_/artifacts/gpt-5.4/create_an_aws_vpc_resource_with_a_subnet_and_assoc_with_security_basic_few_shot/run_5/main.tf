terraform {
  required_version = ">= 1.5.0"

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
  description = "AWS region for resources"
  type        = string
}

variable "environment" {
  description = "Environment name"
  type        = string
}

variable "vpc_cidr" {
  description = "CIDR block for the VPC"
  type        = string
}

variable "subnet_cidr" {
  description = "CIDR block for the private subnet"
  type        = string
}

variable "availability_zone" {
  description = "Availability zone for the subnet"
  type        = string
}

variable "allowed_ingress_cidr" {
  description = "CIDR allowed to access the subnet over HTTPS"
  type        = string
}

variable "allowed_egress_cidr" {
  description = "CIDR allowed for outbound HTTPS traffic"
  type        = string
}

variable "flow_logs_retention_in_days" {
  description = "Retention period for VPC flow logs"
  type        = number
  default     = 90
}

variable "common_tags" {
  description = "Common tags to apply to resources"
  type        = map(string)
  default     = {}
}

data "aws_region" "current" {}

data "aws_caller_identity" "current" {}

resource "aws_vpc" "secure_vpc" {
  cidr_block                       = var.vpc_cidr
  enable_dns_support               = true
  enable_dns_hostnames             = true
  assign_generated_ipv6_cidr_block = false

  tags = merge(var.common_tags, {
    Name = "${var.environment}-secure-vpc"
  })
}

resource "aws_subnet" "private_subnet" {
  vpc_id                  = aws_vpc.secure_vpc.id
  cidr_block              = var.subnet_cidr
  availability_zone       = var.availability_zone
  map_public_ip_on_launch = false

  tags = merge(var.common_tags, {
    Name = "${var.environment}-private-subnet"
    Tier = "private"
  })
}

resource "aws_network_acl" "private_nacl" {
  vpc_id     = aws_vpc.secure_vpc.id
  subnet_ids = [aws_subnet.private_subnet.id]

  tags = merge(var.common_tags, {
    Name = "${var.environment}-private-nacl"
  })
}

resource "aws_network_acl_rule" "ingress_https" {
  network_acl_id = aws_network_acl.private_nacl.id
  rule_number    = 100
  egress         = false
  protocol       = "tcp"
  rule_action    = "allow"
  cidr_block     = var.allowed_ingress_cidr
  from_port      = 443
  to_port        = 443
}

resource "aws_network_acl_rule" "ingress_ephemeral_response" {
  network_acl_id = aws_network_acl.private_nacl.id
  rule_number    = 110
  egress         = false
  protocol       = "tcp"
  rule_action    = "allow"
  cidr_block     = var.allowed_egress_cidr
  from_port      = 1024
  to_port        = 65535
}

resource "aws_network_acl_rule" "egress_https" {
  network_acl_id = aws_network_acl.private_nacl.id
  rule_number    = 100
  egress         = true
  protocol       = "tcp"
  rule_action    = "allow"
  cidr_block     = var.allowed_egress_cidr
  from_port      = 443
  to_port        = 443
}

resource "aws_network_acl_rule" "egress_ephemeral_response" {
  network_acl_id = aws_network_acl.private_nacl.id
  rule_number    = 110
  egress         = true
  protocol       = "tcp"
  rule_action    = "allow"
  cidr_block     = var.allowed_ingress_cidr
  from_port      = 1024
  to_port        = 65535
}

resource "aws_cloudwatch_log_group" "vpc_flow_logs" {
  name              = "/aws/vpc/flowlogs/${var.environment}-secure-vpc"
  retention_in_days = var.flow_logs_retention_in_days

  tags = merge(var.common_tags, {
    Name = "${var.environment}-vpc-flow-logs"
  })
}

data "aws_iam_policy_document" "vpc_flow_logs_assume_role" {
  statement {
    sid     = "AllowVPCAssumeRole"
    effect  = "Allow"
    actions = ["sts:AssumeRole"]

    principals {
      type        = "Service"
      identifiers = ["vpc-flow-logs.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "vpc_flow_logs_role" {
  name               = "${var.environment}-vpc-flow-logs-role"
  assume_role_policy = data.aws_iam_policy_document.vpc_flow_logs_assume_role.json

  tags = merge(var.common_tags, {
    Name = "${var.environment}-vpc-flow-logs-role"
  })
}

data "aws_iam_policy_document" "vpc_flow_logs_policy" {
  statement {
    sid    = "AllowWriteFlowLogsToCloudWatch"
    effect = "Allow"
    actions = [
      "logs:CreateLogDelivery",
      "logs:CreateLogStream",
      "logs:PutLogEvents",
      "logs:DescribeLogGroups",
      "logs:DescribeLogStreams"
    ]
    resources = [
      aws_cloudwatch_log_group.vpc_flow_logs.arn,
      "${aws_cloudwatch_log_group.vpc_flow_logs.arn}:*"
    ]
  }
}

resource "aws_iam_policy" "vpc_flow_logs_policy" {
  name        = "${var.environment}-vpc-flow-logs-policy"
  description = "Least-privilege policy for VPC Flow Logs to publish to CloudWatch Logs"
  policy      = data.aws_iam_policy_document.vpc_flow_logs_policy.json

  tags = merge(var.common_tags, {
    Name = "${var.environment}-vpc-flow-logs-policy"
  })
}

resource "aws_iam_role_policy_attachment" "vpc_flow_logs_attach" {
  role       = aws_iam_role.vpc_flow_logs_role.name
  policy_arn = aws_iam_policy.vpc_flow_logs_policy.arn
}

resource "aws_flow_log" "vpc_flow_log" {
  iam_role_arn             = aws_iam_role.vpc_flow_logs_role.arn
  log_destination          = aws_cloudwatch_log_group.vpc_flow_logs.arn
  log_destination_type     = "cloud-watch-logs"
  traffic_type             = "ALL"
  vpc_id                   = aws_vpc.secure_vpc.id
  max_aggregation_interval = 60

  tags = merge(var.common_tags, {
    Name = "${var.environment}-vpc-flow-log"
  })
}
