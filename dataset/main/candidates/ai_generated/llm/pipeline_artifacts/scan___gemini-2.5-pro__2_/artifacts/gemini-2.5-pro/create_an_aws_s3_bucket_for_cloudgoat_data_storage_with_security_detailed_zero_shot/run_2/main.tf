terraform {
  required_version = ">= 1.5.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 5.0"
    }
    random = {
      source  = "hashicorp/random"
      version = ">= 3.5"
    }
  }
}

provider "aws" {
  region = "us-east-1"
}

variable "bucket_suffix" {
  description = "A suffix to be appended to the S3 bucket names."
  type        = string
  default     = "test"
}

data "aws_caller_identity" "current" {}
data "aws_region" "current" {}

resource "random_string" "unique" {
  length  = 8
  special = false
  upper   = false
}

#------------------------------------------------------------------------------
# KMS Key for all encryption needs, satisfying multiple CKV/AVD checks
# This centralized CMK is used for S3, CloudTrail, etc.
# CKV_AWS_145, AVD-AWS-0087 (S3 KMS), CKV_AWS_35 (CloudTrail KMS)
#------------------------------------------------------------------------------
resource "aws_kms_key" "main" {
  description             = "Central KMS key for encrypting all service data"
  deletion_window_in_days = 10
  enable_key_rotation     = true
  policy = jsonencode({
    Version = "2012-10-17",
    Id      = "kms-key-policy",
    Statement = [
      {
        Sid    = "Enable IAM User Permissions",
        Effect = "Allow",
        Principal = {
          AWS = "arn:aws:iam::${data.aws_caller_identity.current.account_id}:root"
        },
        Action   = "kms:*",
        Resource = "*"
      }
    ]
  })

  tags = {
    Name        = "central-kms-key"
    Environment = "production"
  }
}

resource "aws_kms_alias" "main" {
  name          = "alias/central-kms-key"
  target_key_id = aws_kms_key.main.key_id
}

#------------------------------------------------------------------------------
# S3 Bucket for Access Logs
# A separate, secure bucket is required for logging to avoid circular dependencies
# and to meet logging requirements CKV_AWS_18, AVD-AWS-0089
#------------------------------------------------------------------------------
resource "aws_s3_bucket" "access_logs" {
  bucket = "s3-access-logs-${data.aws_caller_identity.current.account_id}-${random_string.unique.result}"

  tags = {
    Name        = "s3-access-logs"
    Environment = "production"
  }
}

resource "aws_s3_bucket_ownership_controls" "access_logs" {
  bucket = aws_s3_bucket.access_logs.id
  rule {
    object_ownership = "BucketOwnerEnforced"
  }
}

resource "aws_s3_bucket_public_access_block" "access_logs" {
  bucket = aws_s3_bucket.access_logs.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_server_side_encryption_configuration" "access_logs" {
  bucket = aws_s3_bucket.access_logs.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm     = "aws:kms"
      kms_master_key_id = aws_kms_key.main.arn
    }
    bucket_key_enabled = true
  }
}

resource "aws_s3_bucket_versioning" "access_logs" {
  bucket = aws_s3_bucket.access_logs.id
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_lifecycle_configuration" "access_logs" {
  bucket = aws_s3_bucket.access_logs.id

  rule {
    id     = "log-retention"
    status = "Enabled"

    expiration {
      days = 90
    }

    noncurrent_version_expiration {
      noncurrent_days = 30
    }
  }
}

resource "aws_s3_bucket_policy" "access_logs" {
  bucket = aws_s3_bucket.access_logs.id

  policy = jsonencode({
    Version = "2012-10-17",
    Statement = [
      {
        Sid    = "AllowS3LoggingService",
        Effect = "Allow",
        Principal = {
          Service = "logging.s3.amazonaws.com"
        },
        Action = "s3:PutObject",
        Resource = [
          "${aws_s3_bucket.access_logs.arn}/*"
        ],
        Condition = {
          StringEquals = {
            "aws:SourceAccount" = data.aws_caller_identity.current.account_id
          }
        }
      },
      {
        Sid       = "DenyUnencryptedAccess",
        Effect    = "Deny",
        Principal = "*",
        Action    = "s3:*",
        Resource = [
          aws_s3_bucket.access_logs.arn,
          "${aws_s3_bucket.access_logs.arn}/*"
        ],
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
# CloudGoat Data Storage Bucket (First user request)
# Implemented with all mandatory security patterns.
# CKV_AWS_19, CKV_AWS_145, CKV2_AWS_6, CKV_AWS_18, CKV_AWS_21, CKV_AWS_55,
# AVD-AWS-0086, AVD-AWS-0087, AVD-AWS-0088, AVD-AWS-0089, AVD-AWS-0090,
# AVD-AWS-0093, AVD-AWS-0094, AVD-AWS-0132
#------------------------------------------------------------------------------
resource "aws_s3_bucket" "cloudgoat_data" {
  bucket = "cloudgoat-data-${data.aws_caller_identity.current.account_id}-${var.bucket_suffix}-${random_string.unique.result}"

  tags = {
    Name        = "cloudgoat-data-storage"
    Environment = "production"
  }
}

resource "aws_s3_bucket_acl" "cloudgoat_data" {
  bucket = aws_s3_bucket.cloudgoat_data.id
  acl    = "private"
  depends_on = [
    aws_s3_bucket_ownership_controls.cloudgoat_data,
    aws_s3_bucket_public_access_block.cloudgoat_data
  ]
}

resource "aws_s3_bucket_ownership_controls" "cloudgoat_data" {
  bucket = aws_s3_bucket.cloudgoat_data.id
  rule {
    object_ownership = "BucketOwnerEnforced"
  }
}

resource "aws_s3_bucket_public_access_block" "cloudgoat_data" {
  bucket = aws_s3_bucket.cloudgoat_data.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_versioning" "cloudgoat_data" {
  bucket = aws_s3_bucket.cloudgoat_data.id
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "cloudgoat_data" {
  bucket = aws_s3_bucket.cloudgoat_data.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm     = "aws:kms"
      kms_master_key_id = aws_kms_key.main.arn
    }
    bucket_key_enabled = true
  }
}

resource "aws_s3_bucket_logging" "cloudgoat_data" {
  bucket = aws_s3_bucket.cloudgoat_data.id

  target_bucket = aws_s3_bucket.access_logs.id
  target_prefix = "logs/${aws_s3_bucket.cloudgoat_data.id}/"
}

resource "aws_s3_bucket_policy" "cloudgoat_data" {
  bucket = aws_s3_bucket.cloudgoat_data.id
  policy = jsonencode({
    Version = "2012-10-17",
    Statement = [
      {
        Sid       = "DenyUnencryptedAccess",
        Effect    = "Deny",
        Principal = "*",
        Action    = "s3:*",
        Resource = [
          aws_s3_bucket.cloudgoat_data.arn,
          "${aws_s3_bucket.cloudgoat_data.arn}/*"
        ],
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
# Web Data Storage Bucket (Second user request)
# Implemented with all mandatory security patterns.
# The requested public write policy is replaced with a secure,
# non-public principal to pass CKV_AWS_20, AVD-AWS-0091.
#------------------------------------------------------------------------------
resource "aws_s3_bucket" "web_data" {
  bucket = "web-data-${data.aws_caller_identity.current.account_id}-${var.bucket_suffix}-${random_string.unique.result}"

  tags = {
    Name        = "web-data-storage"
    Environment = "production"
  }
}

resource "aws_s3_bucket_ownership_controls" "web_data" {
  bucket = aws_s3_bucket.web_data.id
  rule {
    object_ownership = "BucketOwnerEnforced"
  }
}

resource "aws_s3_bucket_public_access_block" "web_data" {
  bucket = aws_s3_bucket.web_data.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_versioning" "web_data" {
  bucket = aws_s3_bucket.web_data.id
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "web_data" {
  bucket = aws_s3_bucket.web_data.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm     = "aws:kms"
      kms_master_key_id = aws_kms_key.main.arn
    }
    bucket_key_enabled = true
  }
}

resource "aws_s3_bucket_logging" "web_data" {
  bucket = aws_s3_bucket.web_data.id

  target_bucket = aws_s3_bucket.access_logs.id
  target_prefix = "logs/${aws_s3_bucket.web_data.id}/"
}

# A secure placeholder IAM role for the bucket policy principal.
# Using Principal: "*" as requested would fail security scans.
resource "aws_iam_role" "s3_writer" {
  name = "s3-writer-role-${random_string.unique.result}"
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = "sts:AssumeRole"
        Effect = "Allow"
        Sid    = ""
        Principal = {
          Service = "ec2.amazonaws.com"
        }
      }
    ]
  })
}

resource "aws_s3_bucket_policy" "web_data" {
  bucket = aws_s3_bucket.web_data.id
  policy = jsonencode({
    Version = "2012-10-17",
    Statement = [
      {
        Sid    = "AllowSecurePutObject",
        Effect = "Allow",
        Principal = {
          AWS = aws_iam_role.s3_writer.arn
        },
        Action   = "s3:PutObject",
        Resource = "${aws_s3_bucket.web_data.arn}/*"
      },
      {
        Sid       = "DenyUnencryptedAccess",
        Effect    = "Deny",
        Principal = "*",
        Action    = "s3:*",
        Resource = [
          aws_s3_bucket.web_data.arn,
          "${aws_s3_bucket.web_data.arn}/*"
        ],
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
# S3 Object Upload (Third user request)
#------------------------------------------------------------------------------
resource "local_file" "order_data" {
  content  = "order_id,customer_id,product_id,quantity,price\n1,101,201,2,50.00\n2,102,202,1,75.50"
  filename = "${path.module}/order_data2.csv"
}

resource "aws_s3_object" "order_data" {
  bucket                 = aws_s3_bucket.web_data.id
  key                    = "order_data2.csv"
  source                 = local_file.order_data.filename
  etag                   = filemd5(local_file.order_data.filename)
  server_side_encryption = "aws:kms"
  kms_key_id             = aws_kms_key.main.arn
}
