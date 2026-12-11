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
  region = "us-east-1"
}

# Standard tags for resource identification and cost allocation
locals {
  tags = {
    Terraform   = "true"
    Environment = "example"
    Project     = "vpc-egress-only"
  }
}

# KMS Customer-Managed Key for encrypting logs and other resources
resource "aws_kms_key" "main" {
  description             = "KMS key for encrypting VPC logs and associated resources"
  deletion_window_in_days = 10
  enable_key_rotation     = true # Security Best Practice: Enable automatic key rotation

  tags = local.tags
}

# S3 bucket to store VPC Flow Logs
resource "aws_s3_bucket" "vpc_flow_logs" {
  bucket = "example-vpc-flow-logs-bucket-${random_id.bucket_suffix.hex}"

  tags = local.tags
}

# S3 Bucket Public Access Block configuration
# Security Control: Ensures the bucket is not publicly accessible
resource "aws_s3_bucket_public_access_block" "vpc_flow_logs" {
  bucket = aws_s3_bucket.vpc_flow_logs.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# S3 Bucket server-side encryption configuration
# Security Control: Encrypts data at rest using a customer-managed KMS key
resource "aws_s3_bucket_server_side_encryption_configuration" "vpc_flow_logs" {
  bucket = aws_s3_bucket.vpc_flow_logs.id

  rule {
    apply_server_side_encryption_by_default {
      kms_master_key_id = aws_kms_key.main.arn
      sse_algorithm     = "aws:kms"
    }
  }
}

# S3 Bucket versioning configuration
# Security Control: Protects against accidental deletion or modification
resource "aws_s3_bucket_versioning" "vpc_flow_logs" {
  bucket = aws_s3_bucket.vpc_flow_logs.id
  versioning_configuration {
    status = "Enabled"
  }
}

# S3 Bucket logging configuration
# Security Control: Enables access logging for the S3 bucket itself
resource "aws_s3_bucket_logging" "vpc_flow_logs" {
  bucket = aws_s3_bucket.vpc_flow_logs.id

  target_bucket = aws_s3_bucket.vpc_flow_logs.id
  target_prefix = "log/"
}

# S3 Bucket lifecycle configuration for log retention
# Security Control: Manages log retention and storage costs
resource "aws_s3_bucket_lifecycle_configuration" "vpc_flow_logs" {
  bucket = aws_s3_bucket.vpc_flow_logs.id

  rule {
    id     = "log-retention"
    status = "Enabled"

    transition {
      days          = 90
      storage_class = "STANDARD_IA"
    }

    transition {
      days          = 180
      storage_class = "GLACIER_IR"
    }

    expiration {
      days = 365
    }
  }
}

# S3 Bucket Policy to allow VPC Flow Logs service to write to the bucket
# Security Control: Least-privilege resource-based policy
data "aws_iam_policy_document" "vpc_flow_logs_s3" {
  statement {
    sid = "AWSLogDeliveryWrite"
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
    condition {
      test     = "StringEquals"
      variable = "s3:x-amz-acl"
      values   = ["bucket-owner-full-control"]
    }
  }

  statement {
    sid = "AWSLogDeliveryAclCheck"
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

# Create a Virtual Private Cloud (VPC)
resource "aws_vpc" "main" {
  cidr_block                       = "10.0.0.0/16"
  enable_dns_support               = true
  enable_dns_hostnames             = true
  assign_generated_ipv6_cidr_block = true # Required for Egress-Only Internet Gateway

  tags = merge(local.tags, {
    Name = "example-vpc"
  })
}

# Create a private subnet
# Security Control: Resources in this subnet are not directly accessible from the internet
resource "aws_subnet" "private" {
  vpc_id            = aws_vpc.main.id
  cidr_block        = "10.0.1.0/24"
  availability_zone = "${data.aws_region.current.name}a"
  # Assign an IPv6 CIDR block from the VPC's range
  ipv6_cidr_block = cidrsubnet(aws_vpc.main.ipv6_cidr_block, 8, 1)

  tags = merge(local.tags, {
    Name = "example-private-subnet"
  })
}

# Create the Egress-Only Internet Gateway
# Security Control: Allows outbound-only internet access over IPv6 for instances in private subnets
resource "aws_egress_only_internet_gateway" "main" {
  vpc_id = aws_vpc.main.id

  tags = merge(local.tags, {
    Name = "example-egress-only-igw"
  })
}

# Create a route table for the private subnet
resource "aws_route_table" "private" {
  vpc_id = aws_vpc.main.id

  # Add a route for IPv6 traffic to the Egress-Only IGW
  route {
    ipv6_cidr_block        = "::/0"
    egress_only_gateway_id = aws_egress_only_internet_gateway.main.id
  }

  tags = merge(local.tags, {
    Name = "example-private-rt"
  })
}

# Associate the private route table with the private subnet
resource "aws_route_table_association" "private" {
  subnet_id      = aws_subnet.private.id
  route_table_id = aws_route_table.private.id
}

# VPC Flow Logs to monitor traffic
# Security Control: Provides visibility into network traffic for security analysis
resource "aws_flow_log" "main" {
  log_destination_type = "s3"
  log_destination      = aws_s3_bucket.vpc_flow_logs.arn
  traffic_type         = "ALL" # Capture accepted and rejected traffic
  vpc_id               = aws_vpc.main.id
  log_format           = "$${version} $${account-id} $${interface-id} $${srcaddr} $${dstaddr} $${srcport} $${dstport} $${protocol} $${packets} $${bytes} $${start} $${end} $${action} $${log-status} $${vpc-id} $${subnet-id} $${instance-id} $${tcp-flags} $${type} $${pkt-srcaddr} $${pkt-dstaddr} $${region} $${az-id} $${sublocation-type} $${sublocation-id} $${pkt-src-aws-service} $${pkt-dst-aws-service} $${flow-direction} $${traffic-path}"

  tags = local.tags
}

# Generates a random suffix for the S3 bucket to ensure uniqueness
resource "random_id" "bucket_suffix" {
  byte_length = 8
}

data "aws_region" "current" {}
data "aws_caller_identity" "current" {}
