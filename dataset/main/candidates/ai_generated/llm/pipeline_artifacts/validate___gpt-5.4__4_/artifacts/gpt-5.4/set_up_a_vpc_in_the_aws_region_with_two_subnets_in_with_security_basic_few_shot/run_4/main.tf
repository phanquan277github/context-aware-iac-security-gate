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

  default_tags {
    tags = var.common_tags
  }
}

data "aws_availability_zones" "available" {
  state = "available"
}

# Account context for least-privilege IAM policy scoping
data "aws_caller_identity" "current" {}

# CloudWatch log group for VPC Flow Logs with KMS encryption
resource "aws_cloudwatch_log_group" "vpc_flow_logs" {
  name              = "/aws/vpc/flow-logs/${var.environment}"
  retention_in_days = var.flow_logs_retention_in_days
  kms_key_id        = var.kms_key_arn
}

# IAM trust policy for VPC Flow Logs service
data "aws_iam_policy_document" "flow_logs_assume_role" {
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

resource "aws_iam_role" "flow_logs" {
  name               = "${var.environment}-vpc-flow-logs-role"
  assume_role_policy = data.aws_iam_policy_document.flow_logs_assume_role.json
}

# Least-privilege permissions for publishing VPC Flow Logs to CloudWatch Logs
data "aws_iam_policy_document" "flow_logs_to_cw" {
  statement {
    sid    = "AllowCreateLogStream"
    effect = "Allow"
    actions = [
      "logs:CreateLogStream"
    ]
    resources = [
      "${aws_cloudwatch_log_group.vpc_flow_logs.arn}:*"
    ]
  }

  statement {
    sid    = "AllowPutLogEvents"
    effect = "Allow"
    actions = [
      "logs:PutLogEvents"
    ]
    resources = [
      "${aws_cloudwatch_log_group.vpc_flow_logs.arn}:*"
    ]
  }

  statement {
    sid    = "AllowDescribeLogStreams"
    effect = "Allow"
    actions = [
      "logs:DescribeLogStreams"
    ]
    resources = [
      aws_cloudwatch_log_group.vpc_flow_logs.arn
    ]
  }
}

resource "aws_iam_policy" "flow_logs_to_cw" {
  name   = "${var.environment}-vpc-flow-logs-policy"
  policy = data.aws_iam_policy_document.flow_logs_to_cw.json
}

resource "aws_iam_role_policy_attachment" "flow_logs_to_cw" {
  role       = aws_iam_role.flow_logs.name
  policy_arn = aws_iam_policy.flow_logs_to_cw.arn
}

resource "aws_vpc" "main" {
  cidr_block                           = var.vpc_cidr
  enable_dns_support                   = true
  enable_dns_hostnames                 = true
  assign_generated_ipv6_cidr_block     = false
  instance_tenancy                     = "default"
  enable_network_address_usage_metrics = true

  tags = merge(var.common_tags, {
    Name = "${var.environment}-vpc"
  })
}

# VPC Flow Logs enabled for monitoring and audit
resource "aws_flow_log" "vpc" {
  iam_role_arn             = aws_iam_role.flow_logs.arn
  log_destination          = aws_cloudwatch_log_group.vpc_flow_logs.arn
  log_destination_type     = "cloud-watch-logs"
  traffic_type             = "ALL"
  vpc_id                   = aws_vpc.main.id
  max_aggregation_interval = 60

  tags = merge(var.common_tags, {
    Name = "${var.environment}-vpc-flow-logs"
  })
}

# Public subnets are created only because internet access was explicitly requested
resource "aws_subnet" "subnet_a" {
  vpc_id                                          = aws_vpc.main.id
  cidr_block                                      = var.subnet_cidrs[0]
  availability_zone                               = data.aws_availability_zones.available.names[0]
  map_public_ip_on_launch                         = false
  private_dns_hostname_type_on_launch             = "ip-name"
  enable_resource_name_dns_a_record_on_launch     = false
  enable_resource_name_dns_aaaa_record_on_launch  = false

  tags = merge(var.common_tags, {
    Name = "${var.environment}-subnet-a"
    Tier = "public"
  })
}

resource "aws_subnet" "subnet_b" {
  vpc_id                                          = aws_vpc.main.id
  cidr_block                                      = var.subnet_cidrs[1]
  availability_zone                               = data.aws_availability_zones.available.names[1]
  map_public_ip_on_launch                         = false
  private_dns_hostname_type_on_launch             = "ip-name"
  enable_resource_name_dns_a_record_on_launch     = false
  enable_resource_name_dns_aaaa_record_on_launch  = false

  tags = merge(var.common_tags, {
    Name = "${var.environment}-subnet-b"
    Tier = "public"
  })
}

resource "aws_internet_gateway" "main" {
  vpc_id = aws_vpc.main.id

  tags = merge(var.common_tags, {
    Name = "${var.environment}-igw"
  })
}

resource "aws_route_table" "internet" {
  vpc_id = aws_vpc.main.id

  tags = merge(var.common_tags, {
    Name = "${var.environment}-internet-rt"
  })
}

resource "aws_route" "internet_ipv4" {
  route_table_id         = aws_route_table.internet.id
  destination_cidr_block = "0.0.0.0/0"
  gateway_id             = aws_internet_gateway.main.id
}

resource "aws_route_table_association" "subnet_a" {
  subnet_id      = aws_subnet.subnet_a.id
  route_table_id = aws_route_table.internet.id
}

resource "aws_route_table_association" "subnet_b" {
  subnet_id      = aws_subnet.subnet_b.id
  route_table_id = aws_route_table.internet.id
}

# Security group restricted to explicit database ports only.
# Public ingress is configured because it was explicitly requested.
resource "aws_security_group" "database" {
  name        = "${var.environment}-database-sg"
  description = "Security group for MySQL and PostgreSQL access"
  vpc_id      = aws_vpc.main.id

  ingress {
    description = "MySQL from explicitly requested public source"
    from_port   = 3306
    to_port     = 3306
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  ingress {
    description = "PostgreSQL from explicitly requested public source"
    from_port   = 5432
    to_port     = 5432
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  egress {
    description = "Restrict egress to HTTPS only"
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = [var.vpc_cidr]
  }

  tags = merge(var.common_tags, {
    Name = "${var.environment}-database-sg"
  })
}

resource "aws_db_subnet_group" "database" {
  name       = "${var.environment}-db-subnet-group"
  subnet_ids = [aws_subnet.subnet_a.id, aws_subnet.subnet_b.id]

  tags = merge(var.common_tags, {
    Name = "${var.environment}-db-subnet-group"
  })
}

variable "aws_region" {
  description = "AWS region for deployment"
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

variable "subnet_cidrs" {
  description = "List of two subnet CIDR blocks in different AZs"
  type        = list(string)

  validation {
    condition     = length(var.subnet_cidrs) == 2
    error_message = "Exactly two subnet CIDR blocks must be provided."
  }
}

variable "kms_key_arn" {
  description = "KMS key ARN for encrypting CloudWatch Log Group"
  type        = string
}

variable "flow_logs_retention_in_days" {
  description = "Retention period for VPC Flow Logs"
  type        = number
  default     = 90
}

variable "common_tags" {
  description = "Common tags to apply to all resources"
  type        = map(string)
  default     = {}
}
