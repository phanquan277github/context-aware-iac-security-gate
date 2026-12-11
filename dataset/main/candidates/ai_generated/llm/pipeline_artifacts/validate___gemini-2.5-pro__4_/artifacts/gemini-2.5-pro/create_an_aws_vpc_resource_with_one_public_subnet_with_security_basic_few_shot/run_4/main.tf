terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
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
  description = "The deployment environment (e.g., dev, prod)."
  type        = string
  default     = "dev"
}

variable "vpc_cidr_block" {
  description = "The CIDR block for the VPC."
  type        = string
  default     = "10.0.0.0/16"
}

variable "public_subnet_cidr_block" {
  description = "The CIDR block for the public subnet."
  type        = string
  default     = "10.0.1.0/24"
}

variable "private_subnet_cidr_block" {
  description = "The CIDR block for the private subnet."
  type        = string
  default     = "10.0.2.0/24"
}

variable "availability_zone_a" {
  description = "The first availability zone for subnets."
  type        = string
  default     = "us-east-1a"
}

variable "availability_zone_b" {
  description = "The second availability zone for subnets."
  type        = string
  default     = "us-east-1b"
}

variable "common_tags" {
  description = "A map of tags to apply to all resources."
  type        = map(string)
  default = {
    ManagedBy = "Terraform"
  }
}

#
# VPC and Core Networking
#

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

resource "aws_internet_gateway" "main" {
  vpc_id = aws_vpc.main.id

  tags = merge(
    var.common_tags,
    {
      Name = "${var.environment}-igw"
    }
  )
}

resource "aws_subnet" "public" {
  vpc_id                  = aws_vpc.main.id
  cidr_block              = var.public_subnet_cidr_block
  availability_zone       = var.availability_zone_a
  map_public_ip_on_launch = true # Enable for public-facing resources like load balancers

  tags = merge(
    var.common_tags,
    {
      Name = "${var.environment}-public-subnet"
    }
  )
}

resource "aws_subnet" "private" {
  vpc_id                  = aws_vpc.main.id
  cidr_block              = var.private_subnet_cidr_block
  availability_zone       = var.availability_zone_b # Place in a different AZ for high availability
  map_public_ip_on_launch = false                   # Security Best Practice: Do not assign public IPs in private subnets

  tags = merge(
    var.common_tags,
    {
      Name = "${var.environment}-private-subnet"
    }
  )
}

#
# Routing for Public Subnet
#

resource "aws_route_table" "public" {
  vpc_id = aws_vpc.main.id

  # Security: Route to the Internet Gateway only for the public subnet.
  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.main.id
  }

  tags = merge(
    var.common_tags,
    {
      Name = "${var.environment}-public-rt"
    }
  )
}

resource "aws_route_table_association" "public" {
  subnet_id      = aws_subnet.public.id
  route_table_id = aws_route_table.public.id
}

#
# Routing for Private Subnet (with NAT Gateway)
#

resource "aws_eip" "nat" {
  domain = "vpc" # aws_eip's 'vpc' attribute is deprecated, use 'domain' instead

  tags = merge(
    var.common_tags,
    {
      Name = "${var.environment}-nat-eip"
    }
  )
}

resource "aws_nat_gateway" "main" {
  allocation_id = aws_eip.nat.id
  subnet_id     = aws_subnet.public.id

  tags = merge(
    var.common_tags,
    {
      Name = "${var.environment}-nat-gw"
    }
  )

  depends_on = [aws_internet_gateway.main]
}

resource "aws_route_table" "private" {
  vpc_id = aws_vpc.main.id

  # Security: Route outbound internet traffic through NAT Gateway, keeping resources private.
  route {
    cidr_block     = "0.0.0.0/0"
    nat_gateway_id = aws_nat_gateway.main.id
  }

  tags = merge(
    var.common_tags,
    {
      Name = "${var.environment}-private-rt"
    }
  )
}

resource "aws_route_table_association" "private" {
  subnet_id      = aws_subnet.private.id
  route_table_id = aws_route_table.private.id
}

#
# Logging and Monitoring Controls
#

# Security: CloudWatch Log Group for storing encrypted VPC Flow Logs.
resource "aws_cloudwatch_log_group" "vpc_flow_logs" {
  name              = "/aws/vpc/${var.environment}-flow-logs"
  retention_in_days = 90 # Set a log retention period according to compliance needs.
  kms_key_id        = aws_kms_key.logging.arn

  tags = merge(
    var.common_tags,
    {
      Name = "${var.environment}-vpc-flow-logs-group"
    }
  )
}

# Security: Customer-managed KMS key for encrypting logs at rest.
resource "aws_kms_key" "logging" {
  description             = "KMS key for encrypting VPC Flow Logs"
  deletion_window_in_days = 10
  enable_key_rotation     = true

  tags = merge(
    var.common_tags,
    {
      Name = "${var.environment}-logging-kms-key"
    }
  )
}

# Security: IAM role with a least-privilege policy allowing the Flow Logs service to write to CloudWatch.
resource "aws_iam_role" "vpc_flow_logs" {
  name = "${var.environment}-vpc-flow-logs-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = "sts:AssumeRole"
        Effect = "Allow"
        Sid    = ""
        Principal = {
          Service = "vpc-flow-logs.amazonaws.com"
        }
      },
    ]
  })
}

# Security: Least-privilege IAM policy. No wildcards in actions or resources.
data "aws_iam_policy_document" "vpc_flow_logs" {
  statement {
    sid    = "AllowFlowLogsToCloudWatch"
    effect = "Allow"
    actions = [
      "logs:CreateLogStream",
      "logs:PutLogEvents",
      "logs:DescribeLogStreams"
    ]
    resources = [aws_cloudwatch_log_group.vpc_flow_logs.arn]
  }
}

resource "aws_iam_policy" "vpc_flow_logs" {
  name        = "${var.environment}-vpc-flow-logs-policy"
  description = "Allows VPC Flow Logs to publish to CloudWatch Logs."
  policy      = data.aws_iam_policy_document.vpc_flow_logs.json
}

resource "aws_iam_role_policy_attachment" "vpc_flow_logs" {
  role       = aws_iam_role.vpc_flow_logs.name
  policy_arn = aws_iam_policy.vpc_flow_logs.arn
}

# Security: Enable VPC Flow Logs to capture all IP traffic for monitoring and threat detection.
resource "aws_flow_log" "main" {
  iam_role_arn         = aws_iam_role.vpc_flow_logs.arn
  log_destination      = aws_cloudwatch_log_group.vpc_flow_logs.arn
  log_destination_type = "cloud-watch-logs"
  traffic_type         = "ALL"
  vpc_id               = aws_vpc.main.id

  # Use the latest version for more detailed fields
  log_format = "$${version} $${account-id} $${interface-id} $${srcaddr} $${dstaddr} $${srcport} $${dstport} $${protocol} $${packets} $${bytes} $${start} $${end} $${action} $${log-status} $${vpc-id} $${subnet-id} $${instance-id} $${tcp-flags} $${type} $${pkt-srcaddr} $${pkt-dstaddr} $${region} $${az-id} $${sublocation-type} $${sublocation-id} $${pkt-src-aws-service} $${pkt-dst-aws-service} $${flow-direction} $${traffic-path}"

  tags = merge(
    var.common_tags,
    {
      Name = "${var.environment}-vpc-flow-log"
    }
  )
}
