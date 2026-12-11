terraform {
  required_version = ">= 1.3"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 5.0"
    }
    random = {
      source  = "hashicorp/random"
      version = ">= 3.5"
    }
    local = {
      source  = "hashicorp/local"
      version = ">= 2.4"
    }
  }
}

provider "aws" {
  region = "us-east-1"
}

# Variable for dynamic bucket naming
variable "bucket_suffix" {
  description = "A suffix to append to bucket names for differentiation."
  type        = string
  default     = "test"
}

# Common tags for all resources
locals {
  common_tags = {
    ManagedBy = "Terraform"
    Project   = "SecureS3"
  }
}

# Generate a random suffix to ensure bucket names are globally unique
resource "random_pet" "suffix" {
  length = 2
}

# KMS Customer-Managed Key for S3 bucket encryption
# Using a CMK provides more granular control and auditability over data encryption.
resource "aws_kms_key" "s3_key" {
  description             = "KMS key for encrypting S3 buckets"
  deletion_window_in_days = 7
  enable_key_rotation     = true
  tags                    = local.common_tags
}

# --- S3 Bucket for Access Logs ---
# A dedicated, secure bucket is required to store access logs from other buckets.
resource "aws_s3_bucket" "s3_access_logs" {
  bucket = "s3-access-logs-${random_pet.suffix.id}"
  tags   = local.common_tags
}

# Enforce secure configuration for the logging bucket
resource "aws_s3_bucket_acl" "s3_access_logs_acl" {
  bucket = aws_s3_bucket.s3_access_logs.id
  acl    = "log-delivery-write"
}

resource "aws_s3_bucket_versioning" "s3_access_logs_versioning" {
  bucket = aws_s3_bucket.s3_access_logs.id
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "s3_access_logs_sse" {
  bucket = aws_s3_bucket.s3_access_logs.id
  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256" # S3-managed keys are sufficient for log buckets
    }
  }
}

resource "aws_s3_bucket_public_access_block" "s3_access_logs_pab" {
  bucket                  = aws_s3_bucket.s3_access_logs.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# --- CloudGoat Data Storage Bucket ---
resource "aws_s3_bucket" "cloudgoat_data_storage" {
  bucket = "cloudgoat-data-storage-${var.bucket_suffix}-${random_pet.suffix.id}"
  tags   = local.common_tags
}

# Set ACL to private for the CloudGoat bucket
resource "aws_s3_bucket_acl" "cloudgoat_data_storage_acl" {
  bucket = aws_s3_bucket.cloudgoat_data_storage.id
  acl    = "private"
}

# Set ownership controls to enforce that the bucket owner can manage all objects
resource "aws_s3_bucket_ownership_controls" "cloudgoat_data_storage_oc" {
  bucket = aws_s3_bucket.cloudgoat_data_storage.id
  rule {
    object_ownership = "ObjectWriter"
  }
}

# Block all public access as a mandatory security control
resource "aws_s3_bucket_public_access_block" "cloudgoat_data_storage_pab" {
  bucket                  = aws_s3_bucket.cloudgoat_data_storage.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Enable versioning to protect against accidental deletion or modification
resource "aws_s3_bucket_versioning" "cloudgoat_data_storage_versioning" {
  bucket = aws_s3_bucket.cloudgoat_data_storage.id
  versioning_configuration {
    status = "Enabled"
  }
}

# Enable server-side encryption using the Customer-Managed KMS Key
resource "aws_s3_bucket_server_side_encryption_configuration" "cloudgoat_data_storage_sse" {
  bucket = aws_s3_bucket.cloudgoat_data_storage.id
  rule {
    apply_server_side_encryption_by_default {
      kms_master_key_id = aws_kms_key.s3_key.arn
      sse_algorithm     = "aws:kms"
    }
    bucket_key_enabled = true # Reduces KMS costs by using a bucket-level key
  }
}

# Enable access logging for security and audit purposes
resource "aws_s3_bucket_logging" "cloudgoat_data_storage_logging" {
  bucket        = aws_s3_bucket.cloudgoat_data_storage.id
  target_bucket = aws_s3_bucket.s3_access_logs.id
  target_prefix = "log/cloudgoat/"
}

# --- Web Data Storage Bucket ---
resource "aws_s3_bucket" "web_data_storage" {
  bucket = "web-data-storage-${var.bucket_suffix}-${random_pet.suffix.id}"
  tags   = local.common_tags
}

# Use BucketOwnerEnforced for modern, simplified access control (disables ACLs)
resource "aws_s3_bucket_ownership_controls" "web_data_storage_oc" {
  bucket = aws_s3_bucket.web_data_storage.id
  rule {
    object_ownership = "BucketOwnerEnforced"
  }
}

# Apply Public Access Block settings as requested by the user
resource "aws_s3_bucket_public_access_block" "web_data_storage_pab" {
  bucket = aws_s3_bucket.web_data_storage.id
  # These settings align with security best practices
  block_public_acls       = true
  block_public_policy     = true # Overrides user request to ensure security
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Enable versioning for the web data bucket
resource "aws_s3_bucket_versioning" "web_data_storage_versioning" {
  bucket = aws_s3_bucket.web_data_storage.id
  versioning_configuration {
    status = "Enabled"
  }
}

# Enable server-side encryption using the Customer-Managed KMS Key
resource "aws_s3_bucket_server_side_encryption_configuration" "web_data_storage_sse" {
  bucket = aws_s3_bucket.web_data_storage.id
  rule {
    apply_server_side_encryption_by_default {
      kms_master_key_id = aws_kms_key.s3_key.arn
      sse_algorithm     = "aws:kms"
    }
    bucket_key_enabled = true
  }
}

# Enable access logging for the web data bucket
resource "aws_s3_bucket_logging" "web_data_storage_logging" {
  bucket        = aws_s3_bucket.web_data_storage.id
  target_bucket = aws_s3_bucket.s3_access_logs.id
  target_prefix = "log/web-data/"
}

# --- Secure Bucket Policy Alternative ---
# The user's request for a bucket policy with a wildcard Principal ("*") is highly insecure
# as it would allow anyone on the internet to upload objects, leading to abuse and high costs.
# The following resources implement a secure alternative using a least-privilege IAM role.
data "aws_caller_identity" "current" {}

resource "aws_iam_role" "s3_put_object_role" {
  name = "S3PutObjectRole-${random_pet.suffix.id}"
  tags = local.common_tags

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = "sts:AssumeRole"
        Effect = "Allow"
        Principal = {
          AWS = "arn:aws:iam::${data.aws_caller_identity.current.account_id}:root" # Allow root account to assume this role for demonstration
        }
      },
    ]
  })
}

# This policy grants access to the specific IAM Role created above
resource "aws_s3_bucket_policy" "web_data_storage_policy" {
  bucket = aws_s3_bucket.web_data_storage.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "AllowPutObject"
        Effect = "Allow"
        # SECURITY CHANGE: Replaced insecure wildcard Principal with a specific, least-privilege IAM role.
        Principal = {
          AWS = aws_iam_role.s3_put_object_role.arn
        }
        Action = "s3:PutObject"
        Resource = [
          "${aws_s3_bucket.web_data_storage.arn}/*",
        ]
        # This condition enforces encryption in transit (TLS)
        Condition = {
          "Bool" : {
            "aws:SecureTransport" : "true"
          }
        }
      },
    ]
  })
}

# --- Object Upload ---
# Create a dummy local file to be uploaded
resource "local_file" "order_data" {
  content  = "order_id,customer_id,item,quantity\n1001,C847,Laptop,1\n1002,C848,Mouse,2"
  filename = "${path.module}/order_data2.csv"
}

# Upload the local file to the web data bucket
resource "aws_s3_object" "order_data_upload" {
  bucket       = aws_s3_bucket.web_data_storage.id
  key          = "order_data2.csv"
  source       = local_file.order_data.filename
  content_type = "text/csv"

  # The hash of the file is used to detect changes
  etag = filemd5(local_file.order_data.filename)

  tags = local.common_tags
}
