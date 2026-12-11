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
  default     = "dev"
}

variable "vpc_ipv4_cidr" {
  description = "The IPv4 CIDR block for the VPC."
  type        = string
  default     = "10.0.0.0/16"
}

variable "subnet_ipv4_cidr" {
  description = "The IPv4 CIDR block for the private subnet."
  type        = string
  default     = "10.0.1.0/24"
}

variable "common_tags" {
  description = "A map of common tags to apply to all resources."
  type        = map(string)
  default = {
    Terraform   = "true"
    Environment = "dev"
  }
}

#--------------------------------------------------------------
# KMS Key for Encryption
#--------------------------------------------------------------

resource "aws_kms_key" "flow_logs_key" {
  description             = "KMS key for encrypting VPC flow logs"
  enable_key_rotation     = true
  deletion_window_in_days = 7

  tags = var.common_tags
}

#--------------------------------------------------------------
# CloudWatch and IAM for VPC Flow Logs
#--------------------------------------------------------------

resource "aws_cloudwatch_log_group" "vpc_flow_logs" {
  name              = "/aws/vpc/${var.environment}-flow-logs"
  retention_in_days = 90

  # Encryption: Encrypt log data at rest using a customer-managed KMS key.
  kms_key_id = aws_kms_key.flow_logs_key.arn

  tags = var.common_tags
}

data "aws_iam_policy_document" "flow_logs_assume_role" {
  # Access Controls: Defines the trust relationship for the IAM role.
  # Restricts usage to the VPC Flow Logs service principal.
  statement {
    actions = ["sts:AssumeRole"]
    principals {
      type        = "Service"
      identifiers = ["vpc-flow-logs.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "flow_logs" {
  name               = "${var.environment}-vpc-flow-logs-role"
  assume_role_policy = data.aws_iam_policy_document.flow_logs_assume_role.json
  tags               = var.common_tags
}

data "aws_iam_policy_document" "flow_logs" {
  # Access Controls: Least-privilege policy grants only necessary permissions
  # to publish flow logs to the specific CloudWatch Log Group. No wildcards used in resource ARN.
  statement {
    actions = [
      "logs:CreateLogGroup",
      "logs:CreateLogStream",
      "logs:PutLogEvents",
      "logs:DescribeLogGroups",
      "logs:DescribeLogStreams"
    ]
    effect    = "Allow"
    resources = [aws_cloudwatch_log_group.vpc_flow_logs.arn]
  }
}

resource "aws_iam_policy" "flow_logs" {
  name   = "${var.environment}-vpc-flow-logs-policy"
  policy = data.aws_iam_policy_document.flow_logs.json
}

resource "aws_iam_role_policy_attachment" "flow_logs" {
  # Access Controls: Attaches the managed policy to the IAM role, avoiding inline policies.
  role       = aws_iam_role.flow_logs.name
  policy_arn = aws_iam_policy.flow_logs.arn
}

#--------------------------------------------------------------
# VPC and Networking
#--------------------------------------------------------------

resource "aws_vpc" "main" {
  cidr_block                       = var.vpc_ipv4_cidr
  assign_generated_ipv6_cidr_block = true
  enable_dns_hostnames             = true
  enable_dns_support               = true

  tags = merge(var.common_tags, {
    Name = "${var.environment}-vpc"
  })
}

resource "aws_flow_log" "main" {
  # Logging: Enables VPC Flow Logs to capture all IP traffic for security analysis.
  log_destination_type = "cloud-watch-logs"
  log_destination      = aws_cloudwatch_log_group.vpc_flow_logs.arn
  iam_role_arn         = aws_iam_role.flow_logs.arn
  traffic_type         = "ALL"
  vpc_id               = aws_vpc.main.id
  depends_on           = [aws_iam_role_policy_attachment.flow_logs]

  tags = var.common_tags
}

resource "aws_subnet" "private" {
  vpc_id            = aws_vpc.main.id
  cidr_block        = var.subnet_ipv4_cidr
  ipv6_cidr_block   = cidrsubnet(aws_vpc.main.ipv6_cidr_block, 8, 1)
  availability_zone = "${var.aws_region}a"

  # No Public Exposure: Disables auto-assignment of public IPv4 addresses for instances.
  map_public_ip_on_launch = false

  tags = merge(var.common_tags, {
    Name = "${var.environment}-private-subnet"
  })
}

resource "aws_egress_only_internet_gateway" "main" {
  # No Public Exposure: Provides outbound-only internet access for IPv6 traffic from the VPC.
  # This prevents inbound connections from the internet over IPv6.
  vpc_id = aws_vpc.main.id

  tags = merge(var.common_tags, {
    Name = "${var.environment}-eoigw"
  })
}

resource "aws_route_table" "private" {
  vpc_id = aws_vpc.main.id

  # No Public Exposure: Route for IPv6 egress traffic via the Egress-Only IG.
  route {
    ipv6_cidr_block = "::/0" # All IPv6 traffic
    egress_only_gateway_id = aws_egress_only_internet_gateway.main.id
  }

  tags = merge(var.common_tags, {
    Name = "${var.environment}-private-rt"
  })
}

resource "aws_route_table_association" "private" {
  subnet_id      = aws_subnet.private.id
  route_table_id = aws_route_table.private.id
}
