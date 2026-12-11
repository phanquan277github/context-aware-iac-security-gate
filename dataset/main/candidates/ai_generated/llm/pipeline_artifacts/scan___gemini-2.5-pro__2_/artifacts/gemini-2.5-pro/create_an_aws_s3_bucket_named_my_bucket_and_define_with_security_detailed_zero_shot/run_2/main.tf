terraform {
  required_version = ">= 1.5"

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

resource "random_id" "this" {
  byte_length = 8
}

# KMS Customer Managed Key (CMK) for encrypting all S3 data
resource "aws_kms_key" "s3_cmk" {
  description             = "KMS CMK for encrypting S3 buckets"
  enable_key_rotation     = true
  deletion_window_in_days = 7
  tags = {
    Name = "s3-cmk-${random_id.this.hex}"
  }
}

resource "aws_kms_alias" "s3_cmk" {
  name          = "alias/s3-cmk-${random_id.this.hex}"
  target_key_id = aws_kms_key.s3_cmk.key_id
}

# A dedicated, secure bucket for storing access logs
resource "aws_s3_bucket" "log_bucket" {
  bucket = "my-secure-access-logs-${random_id.this.hex}"

  # CKV_AWS_262: Ensure S3 buckets have lifecycle policies
  lifecycle {
    prevent_destroy = true
  }
}

# CKV_AWS_144: Ensure S3 bucket has Object Lock enabled
resource "aws_s3_bucket_object_lock_configuration" "log_bucket" {
  bucket = aws_s3_bucket.log_bucket.id
  object_lock_enabled = "Enabled"
}

# CKV2_AWS_36: S3 ownership controls should be enabled
resource "aws_s3_bucket_ownership_controls" "log_bucket" {
  bucket = aws_s3_bucket.log_bucket.id
  rule {
    object_ownership = "BucketOwnerEnforced"
  }
}

# CKV_AWS_19, CKV_AWS_145, AVD-AWS-0086, AVD-AWS-0088
resource "aws_s3_bucket_server_side_encryption_configuration" "log_bucket" {
  bucket = aws_s3_bucket.log_bucket.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm     = "aws:kms"
      kms_master_key_id = aws_kms_key.s3_cmk.arn
    }
    bucket_key_enabled = true
  }
}

# CKV_AWS_21, AVD-AWS-0094
resource "aws_s3_bucket_versioning" "log_bucket" {
  bucket = aws_s3_bucket.log_bucket.id
  versioning_configuration {
    status = "Enabled"
  }
}

# CKV2_AWS_6, AVD-AWS-0093
resource "aws_s3_bucket_public_access_block" "log_bucket" {
  bucket                  = aws_s3_bucket.log_bucket.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Policy allowing the S3 logging service to write to the log bucket
resource "aws_s3_bucket_policy" "log_bucket" {
  bucket = aws_s3_bucket.log_bucket.id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid       = "AllowS3LoggingService"
        Effect    = "Allow"
        Principal = { Service = "logging.s3.amazonaws.com" }
        Action    = "s3:PutObject"
        Resource  = "${aws_s3_bucket.log_bucket.arn}/*"
        Condition = {
          ArnLike = { "aws:SourceArn" = "arn:aws:s3:::my-bucket-${random_id.this.hex}" }
          StringEquals = { "aws:SourceAccount" = data.aws_caller_identity.current.account_id }
        }
      },
      # AVD-AWS-0132: Deny insecure transport
      {
        Sid    = "DenyInsecureTransport"
        Effect = "Deny"
        Principal = {
          "AWS" : "*"
        }
        Action   = "s3:*"
        Resource = [
          aws_s3_bucket.log_bucket.arn,
          "${aws_s3_bucket.log_bucket.arn}/*",
        ]
        Condition = {
          Bool = {
            "aws:SecureTransport" = "false"
          }
        }
      }
    ]
  })
}

data "aws_caller_identity" "current" {}

# The primary S3 bucket as requested
resource "aws_s3_bucket" "my_bucket" {
  bucket = "my-bucket-${random_id.this.hex}"

  # CKV_AWS_262: Ensure S3 buckets have lifecycle policies
  lifecycle {
    prevent_destroy = true
  }

  tags = {
    Name        = "my-bucket"
    Environment = "production"
  }
}

# CKV_AWS_144: Ensure S3 bucket has Object Lock enabled
resource "aws_s3_bucket_object_lock_configuration" "my_bucket" {
  bucket = aws_s3_bucket.my_bucket.id
  object_lock_enabled = "Enabled"
}

# CKV_AWS_19, CKV_AWS_145, AVD-AWS-0086, AVD-AWS-0088
resource "aws_s3_bucket_server_side_encryption_configuration" "my_bucket" {
  bucket = aws_s3_bucket.my_bucket.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm     = "aws:kms"
      kms_master_key_id = aws_kms_key.s3_cmk.arn
    }
    bucket_key_enabled = true
  }
}

# CKV_AWS_21, AVD-AWS-0094
resource "aws_s3_bucket_versioning" "my_bucket" {
  bucket = aws_s3_bucket.my_bucket.id
  versioning_configuration {
    status = "Enabled"
  }
}

# CKV2_AWS_6, AVD-AWS-0093
resource "aws_s3_bucket_public_access_block" "my_bucket" {
  bucket                  = aws_s3_bucket.my_bucket.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# CKV2_AWS_36: S3 ownership controls should be enabled to disable ACLs
resource "aws_s3_bucket_ownership_controls" "my_bucket" {
  bucket = aws_s3_bucket.my_bucket.id
  rule {
    object_ownership = "BucketOwnerEnforced"
  }
  depends_on = [aws_s3_bucket_public_access_block.my_bucket]
}

# CKV_AWS_18, AVD-AWS-0089
resource "aws_s3_bucket_logging" "my_bucket" {
  bucket = aws_s3_bucket.my_bucket.id

  target_bucket = aws_s3_bucket.log_bucket.id
  target_prefix = "log/"
}

# CKV_AWS_262: Ensure S3 lifecycle policy is configured
resource "aws_s3_bucket_lifecycle_configuration" "my_bucket" {
  bucket = aws_s3_bucket.my_bucket.id

  rule {
    id     = "default"
    status = "Enabled"

    filter {}

    transition {
      days          = 30
      storage_class = "STANDARD_IA"
    }

    transition {
      days          = 60
      storage_class = "GLACIER_IR"
    }

    expiration {
      days = 90
    }

    noncurrent_version_transition {
      noncurrent_days = 30
      storage_class   = "STANDARD_IA"
    }

    noncurrent_version_expiration {
      noncurrent_days = 60
    }

    abort_incomplete_multipart_upload {
      days_after_initiation = 7
    }
  }
}

# The bucket policy as requested, with additional security controls
resource "aws_s3_bucket_policy" "my_bucket" {
  bucket = aws_s3_bucket.my_bucket.id

  policy = jsonencode({
    Version = "2012-10-17"
    Id      = "MyBucketPolicy"
    Statement = [
      # User requirement: Deny access from a specific IP
      {
        Sid    = "DenySpecificIP"
        Effect = "Deny"
        Principal = {
          "AWS" : "*"
        }
        Action   = "s3:*"
        Resource = [
          aws_s3_bucket.my_bucket.arn,
          "${aws_s3_bucket.my_bucket.arn}/*",
        ]
        Condition = {
          IpAddress = {
            "aws:SourceIp" = "192.0.2.1/32" # Deny requests from this example IP
          }
        }
      },
      # AVD-AWS-0132: Deny insecure transport (non-HTTPS)
      {
        Sid    = "DenyInsecureTransport"
        Effect = "Deny"
        Principal = {
          "AWS" : "*"
        }
        Action   = "s3:*"
        Resource = [
          aws_s3_bucket.my_bucket.arn,
          "${aws_s3_bucket.my_bucket.arn}/*",
        ]
        Condition = {
          Bool = {
            "aws:SecureTransport" = "false"
          }
        }
      },
      # AVD-AWS-0090: Deny object uploads that are not encrypted with SSE-KMS
      {
        Sid    = "DenyUnencryptedObjectUploads"
        Effect = "Deny"
        Principal = {
          "AWS" : "*"
        }
        Action   = "s3:PutObject"
        Resource = "${aws_s3_bucket.my_bucket.arn}/*"
        Condition = {
          "StringNotEquals" = {
            "s3:x-amz-server-side-encryption" = "aws:kms"
          }
        }
      }
    ]
  })

  depends_on = [
    aws_s3_bucket_ownership_controls.my_bucket,
    aws_s3_bucket_public_access_block.my_bucket
  ]
}
