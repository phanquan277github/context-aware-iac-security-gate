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
  region = "us-east-1"
}

data "aws_caller_identity" "current" {}
data "aws_region" "current" {}

#------------------------------------------------------------------------------
# KMS Customer Managed Key (CMK) for encrypting all logs
#------------------------------------------------------------------------------
resource "aws_kms_key" "logs" {
  description             = "KMS CMK for encrypting all log data at rest"
  deletion_window_in_days = 7
  enable_key_rotation     = true
  policy = jsonencode({
    Version = "2012-10-17"
    Id      = "kms-log-key-policy"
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
    ]
  })

  tags = {
    Name        = "log-encryption-key"
    CreatedBy   = "Terraform"
    Compliance  = "ZeroTrust"
    Description = "Used for encrypting log buckets and groups"
  }
}

resource "aws_kms_alias" "logs" {
  name          = "alias/log-encryption-key"
  target_key_id = aws_kms_key.logs.key_id
}

#------------------------------------------------------------------------------
# S3 Buckets for logging (VPC Flow Logs and S3 Access Logs)
#------------------------------------------------------------------------------
# Bucket for S3 server access logs to avoid circular dependencies
resource "aws_s3_bucket" "s3_access_logs" {
  bucket = "secure-s3-access-logs-${data.aws_caller_identity.current.account_id}-${data.aws_region.current.name}"
  tags = {
    Name        = "s3-access-log-target"
    CreatedBy   = "Terraform"
    Compliance  = "ZeroTrust"
    Description = "Stores server access logs for other S3 buckets"
  }
}

resource "aws_s3_bucket_ownership_controls" "s3_access_logs" {
  bucket = aws_s3_bucket.s3_access_logs.id
  rule {
    object_ownership = "BucketOwnerPreferred"
  }
}

resource "aws_s3_bucket_acl" "s3_access_logs" {
  depends_on = [aws_s3_bucket_ownership_controls.s3_access_logs]
  bucket     = aws_s3_bucket.s3_access_logs.id
  acl        = "log-delivery-write"
}

# Bucket to store VPC Flow Logs
resource "aws_s3_bucket" "vpc_flow_logs" {
  bucket = "secure-vpc-flow-logs-${data.aws_caller_identity.current.account_id}-${data.aws_region.current.name}"
  tags = {
    Name        = "vpc-flow-logs"
    CreatedBy   = "Terraform"
    Compliance  = "ZeroTrust"
    Description = "Stores VPC Flow Logs"
  }
}

# --- S3 Bucket Security Configurations for VPC Flow Log bucket ---
resource "aws_s3_bucket_versioning" "vpc_flow_logs" {
  bucket = aws_s3_bucket.vpc_flow_logs.id
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "vpc_flow_logs" {
  bucket = aws_s3_bucket.vpc_flow_logs.id
  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm     = "aws:kms"
      kms_master_key_id = aws_kms_key.logs.arn
    }
    bucket_key_enabled = true
  }
}

resource "aws_s3_bucket_public_access_block" "vpc_flow_logs" {
  bucket                  = aws_s3_bucket.vpc_flow_logs.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_logging" "vpc_flow_logs" {
  bucket = aws_s3_bucket.vpc_flow_logs.id
  target_bucket = aws_s3_bucket.s3_access_logs.id
  target_prefix = "log/"
}

resource "aws_s3_bucket_policy" "vpc_flow_logs" {
  bucket = aws_s3_bucket.vpc_flow_logs.id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "AWSLogDeliveryWrite"
        Effect = "Allow"
        Principal = {
          Service = "delivery.logs.amazonaws.com"
        }
        Action = "s3:PutObject"
        Resource = [
          "${aws_s3_bucket.vpc_flow_logs.arn}/*",
        ]
        Condition = {
          StringEquals = {
            "aws:SourceAccount" = data.aws_caller_identity.current.account_id
          }
        }
      },
      {
        Sid    = "AWSLogDeliveryAclCheck"
        Effect = "Allow"
        Principal = {
          Service = "delivery.logs.amazonaws.com"
        }
        Action   = "s3:GetBucketAcl"
        Resource = aws_s3_bucket.vpc_flow_logs.arn
        Condition = {
          StringEquals = {
            "aws:SourceAccount" = data.aws_caller_identity.current.account_id
          }
        }
      },
      {
        Sid    = "DenyIncorrectEncryptionHeader"
        Effect = "Deny"
        Principal = {
          "AWS" : "*"
        }
        Action   = "s3:PutObject"
        Resource = "${aws_s3_bucket.vpc_flow_logs.arn}/*"
        Condition = {
          "StringNotEquals" : {
            "s3:x-amz-server-side-encryption" : "aws:kms"
          }
        }
      },
      {
        Sid    = "DenyUnEncryptedObjectUploads"
        Effect = "Deny"
        Principal = {
          "AWS" : "*"
        }
        Action   = "s3:PutObject"
        Resource = "${aws_s3_bucket.vpc_flow_logs.arn}/*"
        Condition = {
          "Null" : {
            "s3:x-amz-server-side-encryption" : "true"
          }
        }
      },
      {
        Sid       = "AllowSSLRequestsOnly"
        Action    = "s3:*"
        Effect    = "Deny"
        Resource  = [
          aws_s3_bucket.vpc_flow_logs.arn,
          "${aws_s3_bucket.vpc_flow_logs.arn}/*"
        ]
        Condition = {
          Bool = {
            "aws:SecureTransport" = "false"
          }
        }
        Principal = {
          "AWS" : "*"
        }
      }
    ]
  })
}

#------------------------------------------------------------------------------
# VPC and associated resources
#------------------------------------------------------------------------------
resource "aws_vpc" "secure_vpc" {
  cidr_block                       = "10.0.0.0/16"
  assign_generated_ipv6_cidr_block = true
  enable_dns_support               = true
  enable_dns_hostnames             = true

  tags = {
    Name        = "secure-vpc"
    CreatedBy   = "Terraform"
    Compliance  = "ZeroTrust"
    Description = "Secure VPC with flow logging and restricted default SG"
  }
}

# CKV2_AWS_12, AVD-AWS-0101: Restrict default security group
resource "aws_default_security_group" "default" {
  vpc_id = aws_vpc.secure_vpc.id

  # No ingress rules by default
  ingress = []

  # No egress rules by default
  egress = []

  tags = {
    Name        = "default-sg-locked"
    CreatedBy   = "Terraform"
    Compliance  = "ZeroTrust"
    Description = "Default SG with all traffic restricted. Do not use."
  }
}

# CKV_AWS_12, CKV2_AWS_11, AVD-AWS-0102: Enable VPC flow logging
resource "aws_flow_log" "vpc_flow_logs" {
  log_destination_type = "s3"
  log_destination      = aws_s3_bucket.vpc_flow_logs.arn
  traffic_type         = "ALL"
  vpc_id               = aws_vpc.secure_vpc.id
  # Per AVD-AWS-0103, max_aggregation_interval should be configured. 60 seconds is the minimum.
  max_aggregation_interval = 60

  tags = {
    Name        = "vpc-flow-logs-to-s3"
    CreatedBy   = "Terraform"
    Compliance  = "ZeroTrust"
    Description = "VPC flow logs for secure-vpc"
  }
}
