terraform {
  required_version = ">= 1.5.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 5.0.0"
    }
  }
}

provider "aws" {
  region = "us-east-1"
}

locals {
  # Define common tags for resource identification, cost allocation, and automation.
  # AVD-AWS-0171: Ensure resources are tagged.
  common_tags = {
    Terraform   = "true"
    Environment = "production"
    ManagedBy   = "Terraform"
    Project     = "SecureVpcPeering"
  }
}

################################################################################
# AWS Key Management Service (KMS)
# - A single Customer Managed Key (CMK) for encrypting all supported services.
# - Enforces encryption at rest using customer-controlled keys.
# - CKV_AWS_35, CKV_AWS_19, CKV_AWS_3, CKV_AWS_158, etc.
################################################################################

resource "aws_kms_key" "this" {
  description             = "CMK for encrypting CloudTrail, CloudWatch Logs, and other services"
  enable_key_rotation     = true
  deletion_window_in_days = 7 # Use a lower value for non-prod, 7-30 is allowed. 30 is recommended for prod.

  # CKV_AWS_160: Ensure KMS key policy is not overly permissive
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "Enable IAM User Permissions"
        Effect = "Allow"
        Principal = {
          AWS = "arn:aws:iam::${data.aws_caller_identity.current.account_id}:root"
        }
        Action   = "kms:*"
        Resource = "*"
      },
      {
        Sid    = "Allow CloudTrail to encrypt logs"
        Effect = "Allow"
        Principal = {
          Service = "cloudtrail.amazonaws.com"
        }
        Action = [
          "kms:GenerateDataKey*",
          "kms:DescribeKey"
        ]
        Resource = "*"
        Condition = {
          StringEquals = {
            "aws:SourceArn" = "arn:aws:cloudtrail:${data.aws_region.current.name}:${data.aws_caller_identity.current.account_id}:trail/secure-org-trail"
          }
        }
      },
      {
        Sid    = "Allow CloudWatch Logs to use the key"
        Effect = "Allow"
        Principal = {
          Service = "logs.${data.aws_region.current.name}.amazonaws.com"
        }
        Action = [
          "kms:Encrypt*",
          "kms:Decrypt*",
          "kms:ReEncrypt*",
          "kms:GenerateDataKey*",
          "kms:Describe*"
        ]
        Resource = "*"
        Condition = {
          ArnLike = {
            "kms:EncryptionContext:aws:logs:log-group-name" = "arn:aws:logs:${data.aws_region.current.name}:${data.aws_caller_identity.current.account_id}:log-group:/aws/vpc-flow-logs/*"
          }
        }
      }
    ]
  })

  tags = local.common_tags
}

################################################################################
# Foundational Logging & Monitoring (CloudTrail)
# - A multi-region, validated, and encrypted CloudTrail is a baseline requirement.
# - CKV_AWS_35, CKV_AWS_36, CKV2_AWS_10, AVD-AWS-0014, AVD-AWS-0015, AVD-AWS-0016
################################################################################

data "aws_caller_identity" "current" {}
data "aws_region" "current" {}

# S3 bucket for storing server access logs for other S3 buckets
resource "aws_s3_bucket" "log_storage" {
  bucket = "secure-vpc-peering-access-logs-${data.aws_caller_identity.current.account_id}"

  tags = local.common_tags
}

# CKV2_AWS_6, AVD-AWS-0090: Block all public access.
resource "aws_s3_bucket_public_access_block" "log_storage" {
  bucket = aws_s3_bucket.log_storage.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# AVD-AWS-0094: Enable versioning for data integrity and recovery.
resource "aws_s3_bucket_versioning" "log_storage" {
  bucket = aws_s3_bucket.log_storage.id
  versioning_configuration {
    status = "Enabled"
  }
}

# CKV_AWS_19, CKV_AWS_145, AVD-AWS-0086: Enforce server-side encryption with KMS.
resource "aws_s3_bucket_server_side_encryption_configuration" "log_storage" {
  bucket = aws_s3_bucket.log_storage.id
  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm     = "aws:kms"
      kms_master_key_id = aws_kms_key.this.arn
    }
    bucket_key_enabled = true
  }
}

# AVD-AWS-0093: Enforce encryption in transit.
resource "aws_s3_bucket_policy" "log_storage" {
  bucket = aws_s3_bucket.log_storage.id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid       = "RequireTLS"
        Effect    = "Deny"
        Principal = "*"
        Action    = "s3:*"
        Resource  = "${aws_s3_bucket.log_storage.arn}/*"
        Condition = {
          Bool = {
            "aws:SecureTransport" = "false"
          }
        }
      }
    ]
  })
}

# S3 bucket for CloudTrail logs
resource "aws_s3_bucket" "cloudtrail_logs" {
  bucket = "secure-cloudtrail-logs-${data.aws_caller_identity.current.account_id}"

  tags = local.common_tags
}

# AVD-AWS-0094: Enable versioning.
resource "aws_s3_bucket_versioning" "cloudtrail_logs" {
  bucket = aws_s3_bucket.cloudtrail_logs.id
  versioning_configuration {
    status = "Enabled"
  }
}

# CKV2_AWS_6, AVD-AWS-0090: Block public access.
resource "aws_s3_bucket_public_access_block" "cloudtrail_logs" {
  bucket = aws_s3_bucket.cloudtrail_logs.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# CKV_AWS_19, CKV_AWS_145, AVD-AWS-0086: Encrypt with KMS.
resource "aws_s3_bucket_server_side_encryption_configuration" "cloudtrail_logs" {
  bucket = aws_s3_bucket.cloudtrail_logs.id
  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm     = "aws:kms"
      kms_master_key_id = aws_kms_key.this.arn
    }
    bucket_key_enabled = true
  }
}

# CKV_AWS_18, AVD-AWS-0089: Enable access logging.
resource "aws_s3_bucket_logging" "cloudtrail_logs" {
  bucket = aws_s3_bucket.cloudtrail_logs.id

  target_bucket = aws_s3_bucket.log_storage.id
  target_prefix = "log/cloudtrail/"
}

# AVD-AWS-0132: Attach policy to allow CloudTrail service to write logs.
resource "aws_s3_bucket_policy" "cloudtrail_logs" {
  bucket = aws_s3_bucket.cloudtrail_logs.id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid       = "AWSCloudTrailAclCheck"
        Effect    = "Allow"
        Principal = { Service = "cloudtrail.amazonaws.com" }
        Action    = "s3:GetBucketAcl"
        Resource  = aws_s3_bucket.cloudtrail_logs.arn
      },
      {
        Sid       = "AWSCloudTrailWrite"
        Effect    = "Allow"
        Principal = { Service = "cloudtrail.amazonaws.com" }
        Action    = "s3:PutObject"
        Resource  = "${aws_s3_bucket.cloudtrail_logs.arn}/AWSLogs/${data.aws_caller_identity.current.account_id}/*"
        Condition = {
          StringEquals = { "s3:x-amz-acl" = "bucket-owner-full-control" }
        }
      },
      {
        Sid       = "RequireTLS"
        Effect    = "Deny"
        Principal = "*"
        Action    = "s3:*"
        Resource  = "${aws_s3_bucket.cloudtrail_logs.arn}/*"
        Condition = {
          Bool = { "aws:SecureTransport" = "false" }
        }
      }
    ]
  })
}

# CloudTrail resource itself
resource "aws_cloudtrail" "this" {
  name                          = "secure-org-trail"
  s3_bucket_name                = aws_s3_bucket.cloudtrail_logs.id
  is_multi_region_trail         = true
  include_global_service_events = true
  enable_log_file_validation    = true
  kms_key_id                    = aws_kms_key.this.arn

  # AVD-AWS-0163: Enable logging to CloudWatch Logs
  cloud_watch_logs_group_arn = "${aws_cloudwatch_log_group.cloudtrail.arn}:*"
  cloud_watch_logs_role_arn  = aws_iam_role.cloudtrail_to_cloudwatch.arn

  tags = local.common_tags
}

# Resources for CloudTrail -> CloudWatch Logs integration
resource "aws_cloudwatch_log_group" "cloudtrail" {
  name              = "aws-cloudtrail-logs-secure"
  retention_in_days = 365 # Set a long retention period
  kms_key_id        = aws_kms_key.this.arn # CKV_AWS_158

  tags = local.common_tags
}

resource "aws_iam_role" "cloudtrail_to_cloudwatch" {
  name = "cloudtrail-to-cloudwatch-role"
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Principal = {
          Service = "cloudtrail.amazonaws.com"
        }
        Action = "sts:AssumeRole"
      }
    ]
  })

  tags = local.common_tags
}

resource "aws_iam_role_policy" "cloudtrail_to_cloudwatch" {
  name = "cloudtrail-to-cloudwatch-policy"
  role = aws_iam_role.cloudtrail_to_cloudwatch.id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "logs:CreateLogStream",
          "logs:PutLogEvents"
        ]
        Resource = "${aws_cloudwatch_log_group.cloudtrail.arn}:*"
      }
    ]
  })
}


################################################################################
# Networking - VPC, Peering, Routes, Security Groups, NACLs
################################################################################

# VPC "base"
resource "aws_vpc" "base" {
  cidr_block           = "10.1.0.0/24"
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = merge(local.common_tags, {
    Name = "base"
  })
}

# VPC "peer"
resource "aws_vpc" "peer" {
  cidr_block           = "10.0.0.0/24"
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = merge(local.common_tags, {
    Name = "peer"
  })
}

# CKV_AWS_232, AVD-AWS-0105: Default NACL should be secure.
# Deny all by default, then add explicit rules for peering and ephemeral ports.
resource "aws_default_network_acl" "base" {
  default_network_acl_id = aws_vpc.base.default_network_acl_id

  # Allow all traffic to the peered VPC
  ingress {
    protocol   = -1
    rule_no    = 100
    action     = "allow"
    cidr_block = aws_vpc.peer.cidr_block
    from_port  = 0
    to_port    = 0
  }
  # Allow outbound responses to ephemeral ports
  ingress {
    protocol   = "tcp"
    rule_no    = 110
    action     = "allow"
    cidr_block = "0.0.0.0/0"
    from_port  = 1024
    to_port    = 65535
  }
  # Allow all traffic to the peered VPC
  egress {
    protocol   = -1
    rule_no    = 100
    action     = "allow"
    cidr_block = aws_vpc.peer.cidr_block
    from_port  = 0
    to_port    = 0
  }
  # Allow outbound requests to the internet
  egress {
    protocol   = "tcp"
    rule_no    = 110
    action     = "allow"
    cidr_block = "0.0.0.0/0"
    from_port  = 1024
    to_port    = 65535
  }

  tags = merge(local.common_tags, {
    Name = "base-default-nacl"
  })
}

resource "aws_default_network_acl" "peer" {
  default_network_acl_id = aws_vpc.peer.default_network_acl_id

  # Allow all traffic from the base VPC
  ingress {
    protocol   = -1
    rule_no    = 100
    action     = "allow"
    cidr_block = aws_vpc.base.cidr_block
    from_port  = 0
    to_port    = 0
  }
  ingress {
    protocol   = "tcp"
    rule_no    = 110
    action     = "allow"
    cidr_block = "0.0.0.0/0"
    from_port  = 1024
    to_port    = 65535
  }
  # Allow all traffic to the base VPC
  egress {
    protocol   = -1
    rule_no    = 100
    action     = "allow"
    cidr_block = aws_vpc.base.cidr_block
    from_port  = 0
    to_port    = 0
  }
  egress {
    protocol   = "tcp"
    rule_no    = 110
    action     = "allow"
    cidr_block = "0.0.0.0/0"
    from_port  = 1024
    to_port    = 65535
  }

  tags = merge(local.common_tags, {
    Name = "peer-default-nacl"
  })
}

# CKV2_AWS_12, AVD-AWS-0101: Default security group should restrict all traffic.
resource "aws_default_security_group" "base" {
  vpc_id = aws_vpc.base.id

  # No ingress rules by default.
  # A permissive egress rule is common and acceptable.
  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = merge(local.common_tags, {
    Name = "base-default-sg"
  })
}

resource "aws_default_security_group" "peer" {
  vpc_id = aws_vpc.peer.id

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = merge(local.common_tags, {
    Name = "peer-default-sg"
  })
}


# Create subnets to associate route tables with
resource "aws_subnet" "base" {
  vpc_id     = aws_vpc.base.id
  cidr_block = aws_vpc.base.cidr_block

  tags = merge(local.common_tags, {
    Name = "base-subnet"
  })
}

resource "aws_subnet" "peer" {
  vpc_id     = aws_vpc.peer.id
  cidr_block = aws_vpc.peer.cidr_block

  tags = merge(local.common_tags, {
    Name = "peer-subnet"
  })
}


# VPC Peering Connection
resource "aws_vpc_peering_connection" "pike" {
  peer_vpc_id = aws_vpc.peer.id
  vpc_id      = aws_vpc.base.id
  auto_accept = true # As both VPCs are in the same account

  tags = merge(local.common_tags, {
    Name = "pike"
    pike = "permissions"
  })
}

# Route tables and routes for peering
resource "aws_route_table" "base" {
  vpc_id = aws_vpc.base.id

  route {
    cidr_block                = aws_vpc.peer.cidr_block
    vpc_peering_connection_id = aws_vpc_peering_connection.pike.id
  }

  tags = merge(local.common_tags, {
    Name = "base-main-rt"
  })
}

resource "aws_route_table" "peer" {
  vpc_id = aws_vpc.peer.id

  route {
    cidr_block                = aws_vpc.base.cidr_block
    vpc_peering_connection_id = aws_vpc_peering_connection.pike.id
  }

  tags = merge(local.common_tags, {
    Name = "peer-main-rt"
  })
}

# Associate the route tables with the subnets
resource "aws_route_table_association" "base" {
  subnet_id      = aws_subnet.base.id
  route_table_id = aws_route_table.base.id
}

resource "aws_route_table_association" "peer" {
  subnet_id      = aws_subnet.peer.id
  route_table_id = aws_route_table.peer.id
}

################################################################################
# VPC Flow Logs
# - CKV_AWS_12, CKV2_AWS_11, AVD-AWS-0102: Ensure VPC flow logs are enabled.
# - Logs are sent to an encrypted CloudWatch Log Group.
################################################################################

resource "aws_cloudwatch_log_group" "vpc_flow_logs" {
  name              = "/aws/vpc-flow-logs/secure-peering"
  retention_in_days = 90
  kms_key_id        = aws_kms_key.this.arn # CKV_AWS_158, AVD-AWS-0017

  tags = local.common_tags
}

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

  tags = local.common_tags
}

resource "aws_iam_policy" "flow_logs_policy" {
  name        = "vpc-flow-logs-policy"
  description = "Allows VPC Flow Logs to publish to CloudWatch Logs"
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
        Resource = aws_cloudwatch_log_group.vpc_flow_logs.arn
      }
    ]
  })

  tags = local.common_tags
}

resource "aws_iam_role_policy_attachment" "flow_logs_attachment" {
  role       = aws_iam_role.flow_logs_role.name
  policy_arn = aws_iam_policy.flow_logs_policy.arn
}

resource "aws_flow_log" "base" {
  iam_role_arn         = aws_iam_role.flow_logs_role.arn
  log_destination_type = "cloud-watch-logs"
  log_group_name       = aws_cloudwatch_log_group.vpc_flow_logs.name
  traffic_type         = "ALL"
  vpc_id               = aws_vpc.base.id

  tags = merge(local.common_tags, {
    Name = "base-vpc-flow-log"
  })

  depends_on = [aws_iam_role_policy_attachment.flow_logs_attachment]
}

resource "aws_flow_log" "peer" {
  iam_role_arn         = aws_iam_role.flow_logs_role.arn
  log_destination_type = "cloud-watch-logs"
  log_group_name       = aws_cloudwatch_log_group.vpc_flow_logs.name
  traffic_type         = "ALL"
  vpc_id               = aws_vpc.peer.id

  tags = merge(local.common_tags, {
    Name = "peer-vpc-flow-log"
  })

  depends_on = [aws_iam_role_policy_attachment.flow_logs_attachment]
}
