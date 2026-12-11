terraform {
  required_version = ">= 1.0"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 5.0"
    }
    random = {
      source  = "hashicorp/random"
      version = ">= 3.0"
    }
  }
}

provider "aws" {
  region = "us-east-1" # Specify your desired AWS region
}

# Use random_pet to ensure globally unique S3 bucket names
resource "random_pet" "bucket_suffix" {
  length = 2
}

#
# KMS Customer-Managed Key (CMK) for S3 Encryption
# Security: Encrypts all S3 data at rest using a customer-controlled key.
#
resource "aws_kms_key" "s3_key" {
  description             = "KMS key for encrypting S3 buckets"
  deletion_window_in_days = 10
  enable_key_rotation     = true

  tags = {
    Name        = "s3-encryption-key"
    Environment = "production"
  }
}

#
# S3 Bucket for Storing Application Data (Source)
#
resource "aws_s3_bucket" "source_data" {
  # Bucket names must be globally unique
  bucket = "source-data-bucket-${random_pet.bucket_suffix.id}"

  tags = {
    Name        = "source-data-bucket"
    Environment = "production"
  }
}

# Security: Enforce encryption at rest using our customer-managed KMS key.
resource "aws_s3_bucket_server_side_encryption_configuration" "source_data_encryption" {
  bucket = aws_s3_bucket.source_data.id

  rule {
    apply_server_side_encryption_by_default {
      kms_master_key_id = aws_kms_key.s3_key.arn
      sse_algorithm     = "aws:kms"
    }
  }
}

# Security: Enable versioning to protect against accidental deletion or modification.
resource "aws_s3_bucket_versioning" "source_data_versioning" {
  bucket = aws_s3_bucket.source_data.id
  versioning_configuration {
    status = "Enabled"
  }
}

# Security: Block all public access to the source bucket.
resource "aws_s3_bucket_public_access_block" "source_data_public_access" {
  bucket = aws_s3_bucket.source_data.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Security: Enforce encryption in transit (TLS) for all requests to the source bucket.
resource "aws_s3_bucket_policy" "source_data_policy" {
  bucket = aws_s3_bucket.source_data.id

  policy = jsonencode({
    Version = "2012-10-17",
    Statement = [
      {
        Sid       = "AllowSSLRequestsOnly",
        Effect    = "Deny",
        Principal = "*",
        Action    = "s3:*",
        Resource = [
          aws_s3_bucket.source_data.arn,
          "${aws_s3_bucket.source_data.arn}/*",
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

#
# S3 Bucket for Storing Access Logs (Target)
#
resource "aws_s3_bucket" "access_logs" {
  # Bucket names must be globally unique
  bucket = "access-logs-bucket-${random_pet.bucket_suffix.id}"

  tags = {
    Name        = "access-logs-bucket"
    Environment = "production"
  }
}

# Security: The S3 log delivery service requires this specific ACL.
# This grants write access only to the AWS logging service principal.
resource "aws_s3_bucket_acl" "access_logs_acl" {
  bucket = aws_s3_bucket.access_logs.id
  acl    = "log-delivery-write"
}


# Security: Enforce encryption at rest for the logs bucket.
resource "aws_s3_bucket_server_side_encryption_configuration" "access_logs_encryption" {
  bucket = aws_s3_bucket.access_logs.id

  rule {
    apply_server_side_encryption_by_default {
      kms_master_key_id = aws_kms_key.s3_key.arn
      sse_algorithm     = "aws:kms"
    }
  }
}

# Security: Enable versioning for the logs bucket as a best practice.
resource "aws_s3_bucket_versioning" "access_logs_versioning" {
  bucket = aws_s3_bucket.access_logs.id
  versioning_configuration {
    status = "Enabled"
  }
}

# Security: Block all public access to the logs bucket.
resource "aws_s3_bucket_public_access_block" "access_logs_public_access" {
  bucket = aws_s3_bucket.access_logs.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Security: Enforce encryption in transit (TLS) for all requests to the logs bucket.
resource "aws_s3_bucket_policy" "access_logs_policy" {
  bucket = aws_s3_bucket.access_logs.id

  policy = jsonencode({
    Version = "2012-10-17",
    Statement = [
      {
        Sid       = "AllowSSLRequestsOnly",
        Effect    = "Deny",
        Principal = "*",
        Action    = "s3:*",
        Resource = [
          aws_s3_bucket.access_logs.arn,
          "${aws_s3_bucket.access_logs.arn}/*",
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

# Security: Configure lifecycle rules for logs to manage retention and costs.
resource "aws_s3_bucket_lifecycle_configuration" "access_logs_lifecycle" {
  bucket = aws_s3_bucket.access_logs.id

  rule {
    id     = "log-lifecycle-rule"
    status = "Enabled"

    # Rule applies to all objects with the "log/" prefix
    filter {
      prefix = "log/"
    }

    # Transition objects to a cheaper storage class after 90 days
    transition {
      days          = 90
      storage_class = "STANDARD_IA"
    }

    # Expire and delete old logs after 365 days
    expiration {
      days = 365
    }
  }
}


#
# Logging Configuration
#
# Security: This resource enables detailed server access logging for the source bucket,
# storing logs securely in the designated logging bucket.
#
resource "aws_s3_bucket_logging" "source_data_logging" {
  bucket = aws_s3_bucket.source_data.id

  target_bucket = aws_s3_bucket.access_logs.id
  target_prefix = "log/"
}
