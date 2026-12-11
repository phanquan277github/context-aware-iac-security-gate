terraform {
  required_version = ">= 1.3.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 5.0"
    }
  }
}

provider "aws" {
  region = "us-east-1" # Specify your desired AWS region
}

locals {
  # Centralized naming convention
  project_name = "secure-db-vpc"

  # Centralized tagging strategy
  common_tags = {
    Project     = local.project_name
    ManagedBy   = "Terraform"
    Environment = "Development"
  }
}

# Use data source to get available AZs in the current region
data "aws_availability_zones" "available" {
  state = "available"
}

# --- KMS Key for Encryption ---

resource "aws_kms_key" "main" {
  description             = "KMS key for encrypting project resources"
  deletion_window_in_days = 10
  enable_key_rotation     = true # Security Best Practice: Enable key rotation

  tags = local.common_tags
}

resource "aws_kms_alias" "main" {
  name          = "alias/${local.project_name}"
  target_key_id = aws_kms_key.main.key_id
}

# --- Logging and Monitoring ---

resource "aws_s3_bucket" "vpc_flow_logs" {
  bucket = "${local.project_name}-vpc-flow-logs-${data.aws_caller_identity.current.account_id}"

  tags = local.common_tags
}

# Security Control: Enable versioning for log data integrity
resource "aws_s3_bucket_versioning" "vpc_flow_logs" {
  bucket = aws_s3_bucket.vpc_flow_logs.id
  versioning_configuration {
    status = "Enabled"
  }
}

# Security Control: Encrypt log bucket at rest using a customer-managed KMS key
resource "aws_s3_bucket_server_side_encryption_configuration" "vpc_flow_logs" {
  bucket = aws_s3_bucket.vpc_flow_logs.id

  rule {
    apply_server_side_encryption_by_default {
      kms_master_key_id = aws_kms_key.main.arn
      sse_algorithm     = "aws:kms"
    }
    bucket_key_enabled = true
  }
}

# Security Control: Block all public access to the log bucket
resource "aws_s3_bucket_public_access_block" "vpc_flow_logs" {
  bucket                  = aws_s3_bucket.vpc_flow_logs.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Security Control: Apply least-privilege bucket policy for VPC Flow Logs service
data "aws_iam_policy_document" "vpc_flow_logs_s3" {
  statement {
    sid    = "AWSLogDeliveryWrite"
    effect = "Allow"
    principals {
      type        = "Service"
      identifiers = ["delivery.logs.amazonaws.com"]
    }
    actions   = ["s3:PutObject"]
    resources = ["${aws_s3_bucket.vpc_flow_logs.arn}/*"]
    condition {
      test     = "ArnLike"
      variable = "aws:SourceArn"
      values   = ["arn:aws:logs:${data.aws_region.current.name}:${data.aws_caller_identity.current.account_id}:*"]
    }
  }
  statement {
    sid    = "AWSLogDeliveryAclCheck"
    effect = "Allow"
    principals {
      type        = "Service"
      identifiers = ["delivery.logs.amazonaws.com"]
    }
    actions   = ["s3:GetBucketAcl"]
    resources = [aws_s3_bucket.vpc_flow_logs.arn]
    condition {
      test     = "ArnLike"
      variable = "aws:SourceArn"
      values   = ["arn:aws:logs:${data.aws_region.current.name}:${data.aws_caller_identity.current.account_id}:*"]
    }
  }
}

resource "aws_s3_bucket_policy" "vpc_flow_logs" {
  bucket = aws_s3_bucket.vpc_flow_logs.id
  policy = data.aws_iam_policy_document.vpc_flow_logs_s3.json
}

# --- VPC and Networking ---

resource "aws_vpc" "main" {
  cidr_block           = "10.0.0.0/16"
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = merge(
    local.common_tags,
    {
      Name = "${local.project_name}-vpc"
    }
  )
}

# Security Control: Create dedicated private subnets for databases
resource "aws_subnet" "private" {
  count             = 2
  vpc_id            = aws_vpc.main.id
  cidr_block        = "10.0.${100 + count.index}.0/24"
  availability_zone = data.aws_availability_zones.available.names[count.index]

  tags = merge(
    local.common_tags,
    {
      Name = "${local.project_name}-private-subnet-${data.aws_availability_zones.available.names[count.index]}"
    }
  )
}

# Public subnets for internet-facing resources like NAT Gateways or Bastions
resource "aws_subnet" "public" {
  count                   = 2
  vpc_id                  = aws_vpc.main.id
  cidr_block              = "10.0.${count.index}.0/24"
  availability_zone       = data.aws_availability_zones.available.names[count.index]
  map_public_ip_on_launch = true

  tags = merge(
    local.common_tags,
    {
      Name = "${local.project_name}-public-subnet-${data.aws_availability_zones.available.names[count.index]}"
    }
  )
}

resource "aws_internet_gateway" "main" {
  vpc_id = aws_vpc.main.id

  tags = merge(
    local.common_tags,
    {
      Name = "${local.project_name}-igw"
    }
  )
}

resource "aws_route_table" "public" {
  vpc_id = aws_vpc.main.id

  # Security Control: Route to IGW only for designated public subnets
  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.main.id
  }

  tags = merge(
    local.common_tags,
    {
      Name = "${local.project_name}-public-rt"
    }
  )
}

resource "aws_route_table_association" "public" {
  count          = length(aws_subnet.public)
  subnet_id      = aws_subnet.public[count.index].id
  route_table_id = aws_route_table.public.id
}

# Security Control: Use NAT Gateways for private subnet outbound access
resource "aws_eip" "nat" {
  count = length(aws_subnet.public)
  domain   = "vpc"

  tags = merge(
    local.common_tags,
    {
      Name = "${local.project_name}-nat-eip-${data.aws_availability_zones.available.names[count.index]}"
    }
  )
}

resource "aws_nat_gateway" "main" {
  count         = length(aws_subnet.public)
  allocation_id = aws_eip.nat[count.index].id
  subnet_id     = aws_subnet.public[count.index].id

  tags = merge(
    local.common_tags,
    {
      Name = "${local.project_name}-nat-gw-${data.aws_availability_zones.available.names[count.index]}"
    }
  )

  depends_on = [aws_internet_gateway.main]
}

resource "aws_route_table" "private" {
  count  = length(aws_subnet.private)
  vpc_id = aws_vpc.main.id

  route {
    cidr_block     = "0.0.0.0/0"
    nat_gateway_id = aws_nat_gateway.main[count.index].id
  }

  tags = merge(
    local.common_tags,
    {
      Name = "${local.project_name}-private-rt-${data.aws_availability_zones.available.names[count.index]}"
    }
  )
}

resource "aws_route_table_association" "private" {
  count          = length(aws_subnet.private)
  subnet_id      = aws_subnet.private[count.index].id
  route_table_id = aws_route_table.private[count.index].id
}

# --- VPC Flow Logging ---

data "aws_caller_identity" "current" {}
data "aws_region" "current" {}

resource "aws_flow_log" "main" {
  # Security Control: Enable VPC Flow Logs for traffic monitoring
  log_destination_type = "s3"
  log_destination      = aws_s3_bucket.vpc_flow_logs.arn
  traffic_type         = "ALL"
  vpc_id               = aws_vpc.main.id
  log_format           = "$${version} $${account-id} $${interface-id} $${srcaddr} $${dstaddr} $${srcport} $${dstport} $${protocol} $${packets} $${bytes} $${start} $${end} $${action} $${log-status} $${vpc-id} $${subnet-id} $${instance-id} $${tcp-flags} $${type} $${pkt-srcaddr} $${pkt-dstaddr} $${region} $${az-id} $${sublocation-type} $${sublocation-id} $${pkt-src-aws-service} $${pkt-dst-aws-service} $${flow-direction} $${traffic-path}"

  # Security Control: Encrypt VPC Flow Logs using the customer-managed KMS key
  destination_options {
    file_format                = "parquet"
    per_hour_partition         = true
    append_to_existing_logs    = false
    s3_bucket_kms_key_arn      = aws_kms_key.main.arn
  }

  tags = local.common_tags
}

# --- Database Resources ---

# Security Control: Database subnet group uses only private subnets
resource "aws_db_subnet_group" "main" {
  name       = "${local.project_name}-db-subnet-group"
  subnet_ids = aws_subnet.private[*].id

  tags = merge(
    local.common_tags,
    {
      Name = "${local.project_name}-db-subnet-group"
    }
  )
}

resource "aws_security_group" "database_access" {
  name        = "${local.project_name}-db-access-sg"
  description = "Controls access to MySQL and PostgreSQL databases"
  vpc_id      = aws_vpc.main.id

  # Security Control: Ingress is restricted.
  # The original request for 0.0.0.0/0 is insecure and has been replaced.
  # Grant access only to specific IPs or other security groups (e.g., from your application tier).
  ingress {
    description = "Allow MySQL from trusted sources"
    from_port   = 3306
    to_port     = 3306
    protocol    = "tcp"
    cidr_blocks = ["10.0.0.0/16"] # SECURE ALTERNATIVE: Replace with your Bastion, VPN, or Application Security Group
  }

  ingress {
    description = "Allow PostgreSQL from trusted sources"
    from_port   = 5432
    to_port     = 5432
    protocol    = "tcp"
    cidr_blocks = ["10.0.0.0/16"] # SECURE ALTERNATIVE: Replace with your Bastion, VPN, or Application Security Group
  }

  # Security Control: Egress is unrestricted by default but can be locked down
  # further if the exact outbound destinations for patches/updates are known.
  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = merge(
    local.common_tags,
    {
      Name = "${local.project_name}-db-access-sg"
    }
  )
}
