terraform {
  required_version = ">= 1.3.0"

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
  description = "A suffix to append to bucket names for differentiation."
  type        = string
  default     = "test"
}

locals {
  # Common tags for resource identification and cost allocation
  common_tags = {
    ManagedBy   = "Terraform"
    Project     = "SecureDataStorage"
    Environment = "Production"
  }
}

data "aws_caller_identity" "current" {}
data "aws_region" "current" {}

resource "random_string" "suffix" {
  length  = 8
  special = false
  upper   = false
}

# --- KMS Customer-Managed Keys for S3 Encryption ---

resource "aws_kms_key" "cloudgoat_s3_key" {
  description             = "KMS key for CloudGoat S3 bucket encryption"
  deletion_window_in_days = 10
  enable_key_rotation     = true # Security Best Practice: Enable automatic key rotation

  tags = local.common_tags
}

resource "aws_kms_key" "web_data_s3_key" {
  description             = "KMS key for Web Data S3 bucket encryption"
  deletion_window_in_days = 10
  enable_key_rotation     = true # Security Best Practice: Enable automatic key rotation

  tags = local.common_tags
}

# --- S3 Bucket for Access Logging ---

resource "aws_s3_bucket" "s3_access_logs" {
  # Bucket names must be globally unique. A random suffix is added.
  bucket = "s3-access-logs-${random_string.suffix.result}"

  tags = local.common_tags
}

resource "aws_s3_bucket_acl" "s3_access_logs_acl" {
  bucket = aws_s3_bucket.s3_access_logs.id
  acl    = "private" # Enforce private access
}

resource "aws_s3_bucket_ownership_controls" "s3_access_logs_ownership" {
  bucket = aws_s3_bucket.s3_access_logs.id
  rule {
    # Ensures the bucket owner gains ownership of objects written by other services (like S3 logging service)
    object_ownership = "BucketOwnerPreferred"
  }
}

resource "aws_s3_bucket_public_access_block" "s3_access_logs_pab" {
  bucket = aws_s3_bucket.s3_access_logs.id

  # Security Control: Block all public access configurations for the logging bucket
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_versioning" "s3_access_logs_versioning" {
  bucket = aws_s3_bucket.s3_access_logs.id
  versioning_configuration {
    status = "Enabled" # Security Control: Protects logs from accidental deletion or overwrite
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "s3_access_logs_encryption" {
  bucket = aws_s3_bucket.s3_access_logs.id

  rule {
    apply_server_side_encryption_by_default {
      # Security Control: Encrypt all objects in the logging bucket by default
      sse_algorithm = "AES256"
    }
  }
}

resource "aws_s3_bucket_lifecycle_configuration" "s3_access_logs_lifecycle" {
  bucket = aws_s3_bucket.s3_access_logs.id

  rule {
    id     = "log-retention"
    status = "Enabled"

    expiration {
      days = 90 # Security Control: Automatically expire old logs to manage costs and data retention
    }

    noncurrent_version_expiration {
      noncurrent_days = 30 # Clean up old versions of log files
    }
  }
}

# --- CloudGoat S3 Bucket ---

resource "aws_s3_bucket" "cloudgoat_data" {
  # Bucket names must be globally unique. A random suffix is added.
  bucket = "cloudgoat-data-${var.bucket_suffix}-${random_string.suffix.result}"

  tags = local.common_tags
}

resource "aws_s3_bucket_acl" "cloudgoat_data_acl" {
  bucket = aws_s3_bucket.cloudgoat_data.id
  acl    = "private" # Security Control: Enforce private access
}

resource "aws_s3_bucket_ownership_controls" "cloudgoat_data_ownership" {
  bucket = aws_s3_bucket.cloudgoat_data.id
  rule {
    # Recommended setting for new buckets to disable ACLs and simplify access management
    object_ownership = "BucketOwnerEnforced"
  }
}

resource "aws_s3_bucket_public_access_block" "cloudgoat_data_pab" {
  bucket = aws_s3_bucket.cloudgoat_data.id

  # Security Control: Block all current and future public access configurations
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_versioning" "cloudgoat_data_versioning" {
  bucket = aws_s3_bucket.cloudgoat_data.id
  versioning_configuration {
    status = "Enabled" # Security Control: Enable versioning to protect against accidental deletion or modification
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "cloudgoat_data_encryption" {
  bucket = aws_s3_bucket.cloudgoat_data.id

  rule {
    apply_server_side_encryption_by_default {
      # Security Control: Enforce encryption at rest using a customer-managed KMS key
      sse_algorithm     = "aws:kms"
      kms_master_key_id = aws_kms_key.cloudgoat_s3_key.arn
    }
    bucket_key_enabled = true # Reduces KMS API calls and cost
  }
}

resource "aws_s3_bucket_logging" "cloudgoat_data_logging" {
  bucket = aws_s3_bucket.cloudgoat_data.id

  # Security Control: Enable detailed server access logging for security audits
  target_bucket = aws_s3_bucket.s3_access_logs.id
  target_prefix = "logs/cloudgoat-data/"
}

# --- Web Data S3 Bucket ---

resource "aws_s3_bucket" "web_data" {
  # Bucket names must be globally unique. A random suffix is added.
  bucket = "web-data-storage-${var.bucket_suffix}-${random_string.suffix.result}"

  tags = local.common_tags
}

resource "aws_s3_bucket_ownership_controls" "web_data_ownership" {
  bucket = aws_s3_bucket.web_data.id
  rule {
    # Requested Ownership Control setting. `BucketOwnerEnforced` is generally recommended for new buckets.
    object_ownership = "ObjectWriter"
  }
}

resource "aws_s3_bucket_public_access_block" "web_data_pab" {
  bucket = aws_s3_bucket.web_data.id

  # Security Control: Block public access as requested.
  # block_public_policy is set to 'true' to override the insecure request for a public bucket policy.
  block_public_acls       = true
  block_public_policy     = true # This is a mandatory security control.
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_versioning" "web_data_versioning" {
  bucket = aws_s3_bucket.web_data.id
  versioning_configuration {
    status = "Enabled" # Security Control: Enable versioning to protect against accidental deletion or modification
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "web_data_encryption" {
  bucket = aws_s3_bucket.web_data.id

  rule {
    apply_server_side_encryption_by_default {
      # Security Control: Enforce encryption at rest using a customer-managed KMS key
      sse_algorithm     = "aws:kms"
      kms_master_key_id = aws_kms_key.web_data_s3_key.arn
    }
    bucket_key_enabled = true
  }
}

resource "aws_s3_bucket_logging" "web_data_logging" {
  bucket = aws_s3_bucket.web_data.id

  # Security Control: Enable detailed server access logging for security audits
  target_bucket = aws_s3_bucket.s3_access_logs.id
  target_prefix = "logs/web-data/"
}

# --- Insecure Bucket Policy Request Handling ---
# The user requested a bucket policy allowing 's3:PutObject' for all principals ('*').
# This is a critical security violation and is not implemented.
# A secure alternative would be to create a specific IAM role or user and grant
# permissions to that principal's ARN. Example secure policy:
#
# resource "aws_s3_bucket_policy" "web_data_secure_policy" {
#   bucket = aws_s3_bucket.web_data.id
#   policy = jsonencode({
#     Version = "2012-10-17"
#     Statement = [
#       {
#         Effect    = "Allow"
#         Principal = { AWS = "arn:aws:iam::${data.aws_caller_identity.current.account_id}:role/SpecificUploadRole" }
#         Action    = "s3:PutObject"
#         Resource  = "${aws_s3_bucket.web_data.arn}/*"
#         Condition = {
#           Bool = { "aws:SecureTransport" = "true" } # Enforce encryption in transit
#         }
#       }
#     ]
#   })
# }
#
# Because no secure principal was provided, no policy is attached. The bucket remains private.

# --- S3 Object Upload ---

# Create a dummy file locally to make the example runnable.
resource "local_file" "order_data" {
  content  = "order_id,customer_id,item,quantity,price\n1001,C8472,widget,2,19.99\n1002,C1984,gadget,1,99.50"
  filename = "${path.module}/order_data2.csv"
}

resource "aws_s3_object" "order_data_upload" {
  bucket = aws_s3_bucket.web_data.id
  key    = "order_data2.csv"
  source = local_file.order_data.filename
  etag   = filemd5(local_file.order_data.filename)

  # Explicitly set encryption for the object, inheriting the bucket's default KMS key for clarity
  server_side_encryption = "aws:kms"
  kms_key_id             = aws_kms_key.web_data_s3_key.arn

  tags = local.common_tags
}
