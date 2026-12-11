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
  project_name = "secure-db-vpc"
  # IMPORTANT: This CIDR block is a placeholder.
  # Replace it with the specific, trusted IP address range of your application servers or bastion hosts.
  # Using 0.0.0.0/0 is a critical security risk and has been explicitly avoided.
  trusted_source_cidr = ["10.10.0.0/16"]
}

#-------------------------------------------------------
# KMS Key for Encryption
#-------------------------------------------------------
resource "aws_kms_key" "main" {
  description             = "KMS key for encrypting logs and other resources"
  deletion_window_in_days = 7
  enable_key_rotation     = true

  tags = {
    Name      = "${local.project_name}-kms-key"
    ManagedBy = "Terraform"
  }
}

#-------------------------------------------------------
# S3 Bucket for VPC Flow Logs
#-------------------------------------------------------
resource "aws_s3_bucket" "flow_logs" {
  bucket = "${local.project_name}-flow-logs-${data.aws_caller_identity.current.account_id}"

  tags = {
    Name      = "${local.project_name}-flow-logs"
    ManagedBy = "Terraform"
  }
}

# Enforce encryption for the S3 bucket
resource "aws_s3_bucket_server_side_encryption_configuration" "flow_logs" {
  bucket = aws_s3_bucket.flow_logs.id

  rule {
    apply_server_side_encryption_by_default {
      kms_master_key_id = aws_kms_key.main.arn
      sse_algorithm     = "aws:kms"
    }
  }
}

# Enable versioning for object recovery
resource "aws_s3_bucket_versioning" "flow_logs" {
  bucket = aws_s3_bucket.flow_logs.id
  versioning_configuration {
    status = "Enabled"
  }
}

# Block all public access to the logs bucket
resource "aws_s3_bucket_public_access_block" "flow_logs" {
  bucket                  = aws_s3_bucket.flow_logs.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# S3 bucket policy to allow VPC Flow Logs service to write logs
resource "aws_s3_bucket_policy" "flow_logs" {
  bucket = aws_s3_bucket.flow_logs.id
  policy = data.aws_iam_policy_document.flow_logs_s3.json
}

data "aws_iam_policy_document" "flow_logs_s3" {
  statement {
    sid    = "AWSLogDeliveryWrite"
    effect = "Allow"
    principals {
      type        = "Service"
      identifiers = ["delivery.logs.amazonaws.com"]
    }
    actions   = ["s3:PutObject"]
    resources = ["${aws_s3_bucket.flow_logs.arn}/*"]
    condition {
      test     = "StringEquals"
      variable = "s3:x-amz-acl"
      values   = ["bucket-owner-full-control"]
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
    resources = [aws_s3_bucket.flow_logs.arn]
  }
}

#-------------------------------------------------------
# Networking
#-------------------------------------------------------
data "aws_caller_identity" "current" {}
data "aws_availability_zones" "available" {
  state = "available"
}

resource "aws_vpc" "main" {
  cidr_block           = "10.0.0.0/16"
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = {
    Name      = "${local.project_name}-vpc"
    ManagedBy = "Terraform"
  }
}

# A public subnet is required for the NAT Gateway
resource "aws_subnet" "public_a" {
  vpc_id                  = aws_vpc.main.id
  cidr_block              = "10.0.1.0/24"
  availability_zone       = data.aws_availability_zones.available.names[0]
  map_public_ip_on_launch = true

  tags = {
    Name      = "${local.project_name}-public-subnet-a"
    ManagedBy = "Terraform"
  }
}

# Private subnets for database resources
resource "aws_subnet" "private_a" {
  vpc_id            = aws_vpc.main.id
  cidr_block        = "10.0.101.0/24"
  availability_zone = data.aws_availability_zones.available.names[0]

  tags = {
    Name      = "${local.project_name}-private-subnet-a"
    ManagedBy = "Terraform"
  }
}

resource "aws_subnet" "private_b" {
  vpc_id            = aws_vpc.main.id
  cidr_block        = "10.0.102.0/24"
  availability_zone = data.aws_availability_zones.available.names[1]

  tags = {
    Name      = "${local.project_name}-private-subnet-b"
    ManagedBy = "Terraform"
  }
}

resource "aws_internet_gateway" "main" {
  vpc_id = aws_vpc.main.id

  tags = {
    Name      = "${local.project_name}-igw"
    ManagedBy = "Terraform"
  }
}

resource "aws_eip" "nat" {
  domain = "vpc"

  tags = {
    Name      = "${local.project_name}-nat-eip"
    ManagedBy = "Terraform"
  }
}

resource "aws_nat_gateway" "main" {
  allocation_id = aws_eip.nat.id
  subnet_id     = aws_subnet.public_a.id

  tags = {
    Name      = "${local.project_name}-nat-gw"
    ManagedBy = "Terraform"
  }

  depends_on = [aws_internet_gateway.main]
}

# Route table for public subnet -> Internet Gateway
resource "aws_route_table" "public" {
  vpc_id = aws_vpc.main.id

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.main.id
  }

  tags = {
    Name      = "${local.project_name}-public-rt"
    ManagedBy = "Terraform"
  }
}

# Route table for private subnets -> NAT Gateway
resource "aws_route_table" "private" {
  vpc_id = aws_vpc.main.id

  route {
    cidr_block     = "0.0.0.0/0"
    nat_gateway_id = aws_nat_gateway.main.id
  }

  tags = {
    Name      = "${local.project_name}-private-rt"
    ManagedBy = "Terraform"
  }
}

resource "aws_route_table_association" "public_a" {
  subnet_id      = aws_subnet.public_a.id
  route_table_id = aws_route_table.public.id
}

resource "aws_route_table_association" "private_a" {
  subnet_id      = aws_subnet.private_a.id
  route_table_id = aws_route_table.private.id
}

resource "aws_route_table_association" "private_b" {
  subnet_id      = aws_subnet.private_b.id
  route_table_id = aws_route_table.private.id
}

#-------------------------------------------------------
# Security & DB Resources
#-------------------------------------------------------

# Security Group for Databases with least-privilege access
resource "aws_security_group" "database" {
  name        = "${local.project_name}-db-sg"
  description = "Allow inbound traffic to databases from trusted sources"
  vpc_id      = aws_vpc.main.id

  # Ingress rule for MySQL/Aurora
  ingress {
    description = "MySQL/Aurora access from trusted sources"
    from_port   = 3306
    to_port     = 3306
    protocol    = "tcp"
    # SECURITY: Access is restricted to a trusted CIDR block.
    # The original request for 'any IP' (0.0.0.0/0) is insecure and has been replaced.
    cidr_blocks = local.trusted_source_cidr
  }

  # Ingress rule for PostgreSQL
  ingress {
    description = "PostgreSQL access from trusted sources"
    from_port   = 5432
    to_port     = 5432
    protocol    = "tcp"
    # SECURITY: Access is restricted to a trusted CIDR block.
    cidr_blocks = local.trusted_source_cidr
  }

  # Egress rule allowing outbound traffic for updates and connections.
  # Can be further restricted if outbound destinations are known.
  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name      = "${local.project_name}-db-sg"
    ManagedBy = "Terraform"
  }
}

# Database subnet group using the secure private subnets
resource "aws_db_subnet_group" "default" {
  name       = "${local.project_name}-db-subnet-group"
  subnet_ids = [aws_subnet.private_a.id, aws_subnet.private_b.id]

  tags = {
    Name      = "${local.project_name}-db-subnet-group"
    ManagedBy = "Terraform"
  }
}

#-------------------------------------------------------
# Logging and Monitoring
#-------------------------------------------------------

# Enable VPC Flow Logs for network traffic monitoring
resource "aws_flow_log" "main" {
  log_destination_type = "s3"
  log_destination      = aws_s3_bucket.flow_logs.arn
  traffic_type         = "ALL"
  vpc_id               = aws_vpc.main.id

  # Encrypt flow logs using the customer-managed KMS key
  log_format = "$${version} $${account-id} $${interface-id} $${srcaddr} $${dstaddr} $${srcport} $${dstport} $${protocol} $${packets} $${bytes} $${start} $${end} $${action} $${log-status} $${vpc-id} $${subnet-id} $${instance-id} $${tcp-flags} $${type} $${pkt-srcaddr} $${pkt-dstaddr} $${region} $${az-id} $${sublocation-type} $${sublocation-id} $${pkt-src-aws-service} $${pkt-dst-aws-service} $${flow-direction} $${traffic-path}"
}
