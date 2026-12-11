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
  region = "us-east-1"
  # Configure your AWS credentials securely, e.g., via environment variables.
}

# --- KMS Key for Encryption ---
# A customer-managed KMS key to provide an auditable trail and fine-grained control over data encryption.
resource "aws_kms_key" "s3_key" {
  description             = "KMS key for encrypting the my_bucket S3 bucket"
  deletion_window_in_days = 10
  enable_key_rotation     = true # Security Best Practice: Enable automatic key rotation.

  tags = {
    Name      = "s3-cmk-for-my-bucket"
    ManagedBy = "Terraform"
  }
}

# --- S3 Bucket for Access Logs ---
# A dedicated, secure bucket to store server access logs for the primary bucket.
resource "aws_s3_bucket" "log_bucket" {
  # Bucket names must be globally unique; a prefix helps avoid naming conflicts.
  bucket_prefix = "my-bucket-access-logs-"

  tags = {
    Name      = "s3-access-logs-for-my-bucket"
    ManagedBy = "Terraform"
  }
}

# Security Control: Block all public access for the log bucket.
resource "aws_s3_bucket_public_access_block" "log_bucket_pab" {
  bucket = aws_s3_bucket.log_bucket.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Security Control: Enable versioning for the log bucket to prevent tampering.
resource "aws_s3_bucket_versioning" "log_bucket_versioning" {
  bucket = aws_s3_bucket.log_bucket.id
  versioning_configuration {
    status = "Enabled"
  }
}

# Security Control: Enable server-side encryption for the log bucket.
resource "aws_s3_bucket_server_side_encryption_configuration" "log_bucket_sse" {
  bucket = aws_s3_bucket.log_bucket.id

  rule {
    apply_server_side_encryption_by_default {
      # S3-managed keys are sufficient and recommended for log buckets.
      sse_algorithm = "AES256"
    }
  }
}

# --- Primary S3 Bucket ---
# The primary S3 bucket requested by the user, with all mandatory security controls applied.
resource "aws_s3_bucket" "my_bucket" {
  # Note: Bucket names are globally unique. 'my_bucket' will likely fail.
  # Change this to a unique name for your environment.
  bucket = "my-bucket"

  tags = {
    Name      = "my-bucket"
    ManagedBy = "Terraform"
  }
}

# Security Control: Block all public access configurations for the bucket.
resource "aws_s3_bucket_public_access_block" "my_bucket_pab" {
  bucket = aws_s3_bucket.my_bucket.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Security Control: Enable versioning to protect against accidental data loss or overwrites.
resource "aws_s3_bucket_versioning" "my_bucket_versioning" {
  bucket = aws_s3_bucket.my_bucket.id
  versioning_configuration {
    status = "Enabled"
  }
}

# Security Control: Enable server-side encryption at rest using the customer-managed KMS key.
resource "aws_s3_bucket_server_side_encryption_configuration" "my_bucket_sse" {
  bucket = aws_s3_bucket.my_bucket.id

  rule {
    apply_server_side_encryption_by_default {
      kms_master_key_id = aws_kms_key.s3_key.arn
      sse_algorithm     = "aws:kms"
    }
    # S3 Bucket Keys reduce the cost of KMS requests.
    bucket_key_enabled = true
  }
}

# Security Control: Enable server access logging for auditing purposes.
resource "aws_s3_bucket_logging" "my_bucket_logging" {
  bucket = aws_s3_bucket.my_bucket.id

  target_bucket = aws_s3_bucket.log_bucket.id
  target_prefix = "logs/"

  depends_on = [aws_s3_bucket_policy.log_bucket_policy]
}

data "aws_caller_identity" "current" {}

# Security Control: Allow the S3 logging service to write to the log bucket.
resource "aws_s3_bucket_policy" "log_bucket_policy" {
  bucket = aws_s3_bucket.log_bucket.id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "AllowS3LoggingService"
        Effect = "Allow"
        Principal = {
          Service = "logging.s3.amazonaws.com"
        }
        Action   = "s3:PutObject"
        Resource = "${aws_s3_bucket.log_bucket.arn}/*"
        Condition = {
          # Restrict writes to logs originating from our specific source bucket and account.
          StringEquals = {
            "aws:SourceAccount" = data.aws_caller_identity.current.account_id
          }
          ArnLike = {
            "aws:SourceArn" = aws_s3_bucket.my_bucket.arn
          }
        }
      }
    ]
  })
}

# --- S3 Bucket Policy for Primary Bucket ---
# The bucket policy requested by the user, with an added mandatory security control.
resource "aws_s3_bucket_policy" "my_bucket_policy" {
  bucket = aws_s3_bucket.my_bucket.id

  policy = jsonencode({
    Version = "2012-10-17"
    Id      = "DenyPolicy"
    Statement = [
      # User Request: Deny all actions from a specific IP address range.
      # Replace '192.0.2.0/24' with the actual IP address CIDR block to deny.
      {
        Sid       = "DenyAccessFromSpecificIP"
        Effect    = "Deny"
        Principal = "*"
        Action    = "s3:*"
        Resource = [
          aws_s3_bucket.my_bucket.arn,
          "${aws_s3_bucket.my_bucket.arn}/*",
        ]
        Condition = {
          IpAddress = {
            "aws:SourceIp" = "192.0.2.0/24"
          }
        }
      },
      # Mandatory Security Control: Enforce encryption in transit (HTTPS).
      # This denies any request that is not sent over a secure TLS connection.
      {
        Sid       = "EnforceTLS"
        Effect    = "Deny"
        Principal = "*"
        Action    = "s3:*"
        Resource  = "${aws_s3_bucket.my_bucket.arn}/*"
        Condition = {
          Bool = {
            "aws:SecureTransport" = "false"
          }
        }
      }
    ]
  })
}
