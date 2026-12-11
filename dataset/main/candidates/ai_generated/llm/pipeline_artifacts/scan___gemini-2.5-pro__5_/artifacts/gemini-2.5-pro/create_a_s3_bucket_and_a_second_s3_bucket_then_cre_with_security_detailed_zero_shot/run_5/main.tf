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
  # This example assumes the user has configured the AWS provider
  # (e.g., via environment variables, shared credentials file).
  # For production, it's recommended to use a specific region.
  region = "us-east-1"
}

# Use a random suffix to ensure bucket names are globally unique
resource "random_pet" "suffix" {
  length = 2
}

data "aws_caller_identity" "current" {}
data "aws_region" "current" {}

#------------------------------------------------------------------------------
# KMS Keys for Bucket Encryption
# Each bucket gets a dedicated, auto-rotating Customer Managed Key (CMK)
#------------------------------------------------------------------------------

resource "aws_kms_key" "primary_bucket_key" {
  description             = "KMS CMK for the primary S3 bucket"
  enable_key_rotation     = true
  deletion_window_in_days = 10
  tags = {
    Name        = "s3-primary-bucket-key"
    Environment = "production"
  }
}

resource "aws_kms_key" "log_bucket_key" {
  description             = "KMS CMK for the S3 logs bucket"
  enable_key_rotation     = true
  deletion_window_in_days = 10
  tags = {
    Name        = "s3-log-bucket-key"
    Environment = "production"
  }
}

#------------------------------------------------------------------------------
# Primary S3 Bucket
# Configured for maximum security and compliance.
#------------------------------------------------------------------------------

resource "aws_s3_bucket" "primary" {
  bucket = "primary-secure-bucket-${random_pet.suffix.id}"

  tags = {
    Name        = "primary-secure-bucket"
    Environment = "production"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "primary" {
  bucket = aws_s3_bucket.primary.id

  rule {
    apply_server_side_encryption_by_default {
      kms_master_key_id = aws_kms_key.primary_bucket_key.arn
      sse_algorithm     = "aws:kms"
    }
    bucket_key_enabled = true
  }
}

resource "aws_s3_bucket_public_access_block" "primary" {
  bucket = aws_s3_bucket.primary.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_versioning" "primary" {
  bucket = aws_s3_bucket.primary.id
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_ownership_controls" "primary" {
  bucket = aws_s3_bucket.primary.id
  rule {
    object_ownership = "BucketOwnerEnforced"
  }
}

resource "aws_s3_bucket_object_lock_configuration" "primary" {
  bucket = aws_s3_bucket.primary.id

  object_lock_enabled = "Enabled"

  rule {
    default_retention {
      mode = "COMPLIANCE"
      days = 7
    }
  }
  depends_on = [aws_s3_bucket_versioning.primary]
}

resource "aws_s3_bucket_policy" "primary" {
  bucket = aws_s3_bucket.primary.id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid       = "AllowSSLRequestsOnly"
        Action    = "s3:*"
        Effect    = "Deny"
        Resource  = [
          aws_s3_bucket.primary.arn,
          "${aws_s3_bucket.primary.arn}/*",
        ]
        Condition = {
          Bool = {
            "aws:SecureTransport" = "false"
          }
        }
        Principal = "*"
      },
    ]
  })
}

#------------------------------------------------------------------------------
# S3 Bucket for Storing Access Logs
# This bucket is also hardened but includes a policy to allow the S3
# logging service principal to write objects.
#------------------------------------------------------------------------------

resource "aws_s3_bucket" "logs" {
  bucket = "logs-secure-bucket-${random_pet.suffix.id}"

  tags = {
    Name        = "s3-access-logs"
    Environment = "production"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "logs" {
  bucket = aws_s3_bucket.logs.id

  rule {
    apply_server_side_encryption_by_default {
      kms_master_key_id = aws_kms_key.log_bucket_key.arn
      sse_algorithm     = "aws:kms"
    }
    bucket_key_enabled = true
  }
}

resource "aws_s3_bucket_public_access_block" "logs" {
  bucket = aws_s3_bucket.logs.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_versioning" "logs" {
  bucket = aws_s3_bucket.logs.id
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_ownership_controls" "logs" {
  bucket = aws_s3_bucket.logs.id
  rule {
    object_ownership = "BucketOwnerEnforced"
  }
}

resource "aws_s3_bucket_object_lock_configuration" "logs" {
  bucket = aws_s3_bucket.logs.id

  object_lock_enabled = "Enabled"

  rule {
    default_retention {
      mode = "GOVERNANCE" # Use GOVERNANCE for logs to allow deletion by privileged users if needed
      days = 365
    }
  }
  depends_on = [aws_s3_bucket_versioning.logs]
}

resource "aws_s3_bucket_policy" "logs" {
  bucket = aws_s3_bucket.logs.id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid       = "AllowSSLRequestsOnly"
        Action    = "s3:*"
        Effect    = "Deny"
        Resource  = [
          aws_s3_bucket.logs.arn,
          "${aws_s3_bucket.logs.arn}/*",
        ]
        Condition = {
          Bool = {
            "aws:SecureTransport" = "false"
          }
        }
        Principal = "*"
      },
      {
        Sid    = "S3ServerAccessLogsPolicy"
        Effect = "Allow"
        Principal = {
          Service = "logging.s3.amazonaws.com"
        }
        Action = "s3:PutObject"
        Resource = "${aws_s3_bucket.logs.arn}/log/*"
        Condition = {
          StringEquals = {
            "aws:SourceAccount" = data.aws_caller_identity.current.account_id
          }
          ArnLike = {
            "aws:SourceArn" = aws_s3_bucket.primary.arn
          }
        }
      }
    ]
  })
}

#------------------------------------------------------------------------------
# Logging Configuration
# Enables server access logging on the primary bucket, targeting the log bucket.
#------------------------------------------------------------------------------

resource "aws_s3_bucket_logging" "primary_logging" {
  bucket = aws_s3_bucket.primary.id

  target_bucket = aws_s3_bucket.logs.id
  target_prefix = "log/"
}
