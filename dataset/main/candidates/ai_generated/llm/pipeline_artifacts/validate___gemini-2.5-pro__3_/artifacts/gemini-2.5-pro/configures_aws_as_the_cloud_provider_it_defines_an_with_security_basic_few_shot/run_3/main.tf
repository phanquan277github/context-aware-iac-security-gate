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
  description = "AWS region for the infrastructure."
  type        = string
  default     = "us-east-1"
}

variable "environment_name" {
  description = "A name for the environment to prefix resources."
  type        = string
  default     = "secure-app"
}

variable "vpc_cidr" {
  description = "The CIDR block for the VPC."
  type        = string
  default     = "10.0.0.0/16"
}

variable "private_subnet_cidr" {
  description = "The CIDR block for the private subnet."
  type        = string
  default     = "10.0.1.0/24"
}

variable "nacl_ingress_cidr" {
  description = "The source CIDR block for the ingress NACL rule."
  type        = string
  default     = "10.3.0.0/18"
}

variable "nacl_egress_cidr" {
  description = "The destination CIDR block for the egress NACL rule."
  type        = string
  default     = "10.3.0.0/18"
}

variable "common_tags" {
  description = "A map of tags to assign to all resources."
  type        = map(string)
  default = {
    Environment = "secure"
    ManagedBy   = "Terraform"
  }
}

# Security Control: KMS key for encrypting logs at rest.
resource "aws_kms_key" "log_key" {
  description             = "KMS key for encrypting CloudWatch logs"
  deletion_window_in_days = 7
  enable_key_rotation     = true
  tags                    = var.common_tags
}

# Security Control: Centralized and encrypted logging for network traffic.
resource "aws_cloudwatch_log_group" "vpc_flow_logs" {
  name              = "/aws/vpc/${var.environment_name}-flow-logs"
  retention_in_days = 90
  kms_key_id        = aws_kms_key.log_key.arn # Encryption at rest for logs.
  tags              = var.common_tags
}

# Security Control: Least-privilege IAM Role for VPC Flow Logs service.
data "aws_iam_policy_document" "flow_logs_assume_role" {
  statement {
    principals {
      type        = "Service"
      identifiers = ["vpc-flow-logs.amazonaws.com"]
    }
    actions = ["sts:AssumeRole"]
  }
}

resource "aws_iam_role" "flow_logs_role" {
  name               = "${var.environment_name}-flow-logs-role"
  assume_role_policy = data.aws_iam_policy_document.flow_logs_assume_role.json
  tags               = var.common_tags
}

# Security Control: Least-privilege IAM Policy with no wildcards on resources.
data "aws_iam_policy_document" "flow_logs_policy" {
  statement {
    effect = "Allow"
    actions = [
      "logs:CreateLogGroup",
      "logs:CreateLogStream",
      "logs:PutLogEvents",
      "logs:DescribeLogGroups",
      "logs:DescribeLogStreams"
    ]
    resources = [aws_cloudwatch_log_group.vpc_flow_logs.arn] # Scoped to specific log group
  }
}

resource "aws_iam_role_policy" "flow_logs_policy" {
  name   = "${var.environment_name}-flow-logs-policy"
  role   = aws_iam_role.flow_logs_role.id
  policy = data.aws_iam_policy_document.flow_logs_policy.json
}

resource "aws_vpc" "main" {
  cidr_block           = var.vpc_cidr
  enable_dns_hostnames = true
  enable_dns_support   = true

  tags = merge(var.common_tags, {
    Name = "${var.environment_name}-vpc"
  })
}

# Security Control: Enable VPC Flow Logs for traffic monitoring and threat detection.
resource "aws_flow_log" "main" {
  log_destination      = aws_cloudwatch_log_group.vpc_flow_logs.arn
  log_destination_type = "cloud-watch-logs"
  iam_role_arn         = aws_iam_role.flow_logs_role.arn
  traffic_type         = "ALL"
  vpc_id               = aws_vpc.main.id

  depends_on = [aws_iam_role_policy.flow_logs_policy]
}

# A subnet is required to associate a Network ACL.
resource "aws_subnet" "private" {
  vpc_id     = aws_vpc.main.id
  cidr_block = var.private_subnet_cidr

  # Security Control: Do not assign public IPs to subnets hosting internal resources.
  map_public_ip_on_launch = false

  tags = merge(var.common_tags, {
    Name = "${var.environment_name}-private-subnet"
  })
}

# Security Control: Custom Network ACL for granular, stateless traffic control.
# By creating a new NACL, we start with a "deny all" posture.
resource "aws_network_acl" "main" {
  vpc_id = aws_vpc.main.id

  tags = merge(var.common_tags, {
    Name = "${var.environment_name}-nacl"
  })
}

# Security Control: Ingress rule implementing least privilege.
# Allows specific traffic from a known source, denies all other.
resource "aws_network_acl_rule" "allow_ingress_http" {
  network_acl_id = aws_network_acl.main.id
  rule_number    = 100
  egress         = false
  protocol       = "tcp" # 6 for TCP
  rule_action    = "allow"
  cidr_block     = var.nacl_ingress_cidr
  from_port      = 80
  to_port        = 80
}

# Security Control: Egress rule implementing least privilege.
# Allows specific outbound traffic to a known destination, denies all other.
resource "aws_network_acl_rule" "allow_egress_https" {
  network_acl_id = aws_network_acl.main.id
  rule_number    = 100
  egress         = true
  protocol       = "tcp" # 6 for TCP
  rule_action    = "allow"
  cidr_block     = var.nacl_egress_cidr
  from_port      = 443
  to_port        = 443
}

# Security Control: Associate the restrictive NACL with the subnet.
resource "aws_network_acl_association" "main" {
  network_acl_id = aws_network_acl.main.id
  subnet_id      = aws_subnet.private.id
}
