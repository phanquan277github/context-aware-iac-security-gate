terraform {
  required_version = ">= 1.3"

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

# Standard tags for resource identification and management
locals {
  standard_tags = {
    ManagedBy = "Terraform"
    Project   = "VpcPeeringExample"
  }
}

#------------------------------------------------------------------------------
# KMS Key for encrypting logs
#------------------------------------------------------------------------------

resource "aws_kms_key" "logging_key" {
  description             = "KMS key for encrypting VPC Flow Logs"
  deletion_window_in_days = 7
  enable_key_rotation     = true

  tags = merge(
    local.standard_tags,
    {
      Name = "vpc-flow-logs-key"
    }
  )
}

#------------------------------------------------------------------------------
# S3 Bucket for storing VPC Flow Logs
# Security Controls: Encryption, Block Public Access, Versioning, Access Logging
#------------------------------------------------------------------------------

resource "aws_s3_bucket" "flow_logs_bucket" {
  bucket_prefix = "vpc-peering-flow-logs-"

  tags = merge(
    local.standard_tags,
    {
      Name = "vpc-peering-flow-logs"
    }
  )
}

resource "aws_s3_bucket_server_side_encryption_configuration" "flow_logs_bucket_encryption" {
  bucket = aws_s3_bucket.flow_logs_bucket.id

  rule {
    apply_server_side_encryption_by_default {
      # Security: Encrypt log data at rest using a customer-managed KMS key
      kms_master_key_id = aws_kms_key.logging_key.arn
      sse_algorithm     = "aws:kms"
    }
    bucket_key_enabled = true
  }
}

resource "aws_s3_bucket_versioning" "flow_logs_bucket_versioning" {
  bucket = aws_s3_bucket.flow_logs_bucket.id

  # Security: Enable versioning to protect against accidental deletion or overwrite
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_public_access_block" "flow_logs_bucket_pab" {
  bucket = aws_s3_bucket.flow_logs_bucket.id

  # Security: Block all public access to the logs bucket
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_logging" "flow_logs_bucket_logging" {
  bucket = aws_s3_bucket.flow_logs_bucket.id

  # Security: Enable access logging for the logs bucket itself
  target_bucket = aws_s3_bucket.flow_logs_bucket.id
  target_prefix = "s3-access-logs/"
}

resource "aws_s3_bucket_policy" "flow_logs_bucket_policy" {
  bucket = aws_s3_bucket.flow_logs_bucket.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "AllowFlowLogsService"
        Effect = "Allow"
        Principal = {
          Service = "delivery.logs.amazonaws.com"
        }
        Action   = "s3:PutObject"
        Resource = "${aws_s3_bucket.flow_logs_bucket.arn}/*"
        Condition = {
          StringEquals = {
            "s3:x-amz-acl" = "bucket-owner-full-control"
          }
        }
      },
      # Security: Enforce encryption in transit (TLS) for all S3 operations
      {
        Sid       = "EnforceTLS"
        Effect    = "Deny"
        Principal = "*"
        Action    = "s3:*"
        Resource  = "${aws_s3_bucket.flow_logs_bucket.arn}/*"
        Condition = {
          Bool = {
            "aws:SecureTransport" = "false"
          }
        }
      }
    ]
  })
}

#------------------------------------------------------------------------------
# VPCs, Peering, and Routing
#------------------------------------------------------------------------------

resource "aws_vpc" "peer" {
  cidr_block           = "10.0.0.0/24"
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = merge(
    local.standard_tags,
    {
      Name = "peer"
    }
  )
}

resource "aws_vpc" "base" {
  cidr_block           = "10.1.0.0/24"
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = merge(
    local.standard_tags,
    {
      Name = "base"
    }
  )
}

resource "aws_vpc_peering_connection" "pike" {
  vpc_id        = aws_vpc.peer.id
  peer_vpc_id   = aws_vpc.base.id
  auto_accept   = true # Auto-accepts the peering request as both VPCs are in the same account

  tags = merge(
    local.standard_tags,
    {
      Name = "pike"
      pike = "permissions"
    }
  )
}

# Security: A peering connection requires explicit route table entries to function.
# Without these, no traffic will be routed between the VPCs.
resource "aws_route" "peer_to_base" {
  route_table_id            = aws_vpc.peer.main_route_table_id
  destination_cidr_block    = aws_vpc.base.cidr_block
  vpc_peering_connection_id = aws_vpc_peering_connection.pike.id
}

resource "aws_route" "base_to_peer" {
  route_table_id            = aws_vpc.base.main_route_table_id
  destination_cidr_block    = aws_vpc.peer.cidr_block
  vpc_peering_connection_id = aws_vpc_peering_connection.pike.id
}

#------------------------------------------------------------------------------
# VPC Flow Logs for Monitoring
#------------------------------------------------------------------------------

resource "aws_iam_role" "flow_logs_role" {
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
      }
    ]
  })
}

resource "aws_iam_policy" "flow_logs_policy" {
  name        = "vpc-flow-logs-policy"
  description = "Allows VPC Flow Logs to publish to S3"

  # Security: Least-privilege policy for Flow Logs service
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
        Resource = "*"
      },
      {
        Action   = "s3:PutObject"
        Effect   = "Allow"
        Resource = "${aws_s3_bucket.flow_logs_bucket.arn}/*"
      }
    ]
  })
}

resource "aws_iam_role_policy_attachment" "flow_logs_attachment" {
  role       = aws_iam_role.flow_logs_role.name
  policy_arn = aws_iam_policy.flow_logs_policy.arn
}

resource "aws_flow_log" "peer_flow_log" {
  iam_role_arn    = aws_iam_role.flow_logs_role.arn
  log_destination = aws_s3_bucket.flow_logs_bucket.arn
  traffic_type    = "ALL"
  vpc_id          = aws_vpc.peer.id

  # Security: Enable VPC Flow Logs for traffic monitoring and threat detection
  log_destination_type = "s3"

  tags = merge(
    local.standard_tags,
    {
      Name = "peer-vpc-flow-log"
    }
  )
}

resource "aws_flow_log" "base_flow_log" {
  iam_role_arn    = aws_iam_role.flow_logs_role.arn
  log_destination = aws_s3_bucket.flow_logs_bucket.arn
  traffic_type    = "ALL"
  vpc_id          = aws_vpc.base.id

  # Security: Enable VPC Flow Logs for traffic monitoring and threat detection
  log_destination_type = "s3"

  tags = merge(
    local.standard_tags,
    {
      Name = "base-vpc-flow-log"
    }
  )
}
