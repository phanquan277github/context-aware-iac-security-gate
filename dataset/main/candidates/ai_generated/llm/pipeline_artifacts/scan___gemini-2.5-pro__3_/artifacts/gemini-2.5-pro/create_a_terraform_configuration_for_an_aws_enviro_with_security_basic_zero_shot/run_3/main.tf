terraform {
  required_version = ">= 1.3.0"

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

data "aws_caller_identity" "current" {}
data "aws_region" "current" {}

resource "random_pet" "suffix" {
  length = 2
}

locals {
  # Per the request, a specific bucket name is required.
  # NOTE: S3 bucket names must be globally unique. This appends a random suffix to avoid collisions.
  # Replace "my-secure-data-bucket" with your desired base name.
  s3_bucket_name         = "my-secure-data-bucket-${random_pet.suffix.id}"
  s3_access_log_bucket_name = "my-secure-access-logs-${random_pet.suffix.id}"
  common_tags = {
    "ManagedBy"   = "Terraform"
    "Environment" = "Production"
  }
}

# --- KMS Key for S3 Encryption ---

resource "aws_kms_key" "s3_key" {
  # Security: Customer-managed key provides more control over encryption.
  description             = "KMS key for encrypting the primary S3 bucket"
  deletion_window_in_days = 10 # Set a deletion window between 7 and 30 days.

  # Security: Enable automatic annual key rotation as a best practice.
  enable_key_rotation = true

  # Security: Least-privilege key policy. Allows account root user to manage the key.
  # Add specific IAM roles or users as needed.
  policy = jsonencode({
    Version = "2012-10-17"
    Id      = "kms-key-policy"
    Statement = [
      {
        Sid    = "EnableIAMUserPermissions"
        Effect = "Allow"
        Principal = {
          AWS = "arn:aws:iam::${data.aws_caller_identity.current.account_id}:root"
        }
        Action   = "kms:*"
        Resource = "*"
      },
    ]
  })

  tags = local.common_tags
}

# --- S3 Bucket for Access Logs ---

resource "aws_s3_bucket" "log_bucket" {
  bucket = local.s3_access_log_bucket_name

  # Security: Prevent accidental public exposure by blocking all public access settings.
  # This resource is now implicitly handled by aws_s3_bucket_public_access_block,
  # but explicitly setting it prevents creation if the provider version is older.
  # We will manage this with the dedicated resource below for clarity.

  tags = local.common_tags
}

# Security: Enforce that the logging bucket is not public.
resource "aws_s3_bucket_public_access_block" "log_bucket" {
  bucket = aws_s3_bucket.log_bucket.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Security: It is recommended to encrypt logs at rest. SSE-S3 is a secure and cost-effective default.
resource "aws_s3_bucket_server_side_encryption_configuration" "log_bucket" {
  bucket = aws_s3_bucket.log_bucket.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

# Security: Enable versioning on the log bucket to prevent accidental deletion or modification of logs.
resource "aws_s3_bucket_versioning" "log_bucket" {
  bucket = aws_s3_bucket.log_bucket.id
  versioning_configuration {
    status = "Enabled"
  }
}

# Security: Grant S3 log delivery service write permissions to this bucket.
resource "aws_s3_bucket_acl" "log_bucket_acl" {
  bucket = aws_s3_bucket.log_bucket.id
  acl    = "log-delivery-write"
}

# --- Primary S3 Bucket ---

resource "aws_s3_bucket" "data_bucket" {
  bucket = local.s3_bucket_name
  tags   = local.common_tags
}

# Security: Block all public access to the data bucket. This is a critical security control.
resource "aws_s3_bucket_public_access_block" "data_bucket" {
  bucket = aws_s3_bucket.data_bucket.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Security: Enable versioning to protect against accidental data deletion or overwrites.
resource "aws_s3_bucket_versioning" "data_bucket" {
  bucket = aws_s3_bucket.data_bucket.id
  versioning_configuration {
    status = "Enabled"
  }
}

# Security: Configure Server-Side Encryption using the Customer-Managed KMS Key (SSE-KMS).
resource "aws_s3_bucket_server_side_encryption_configuration" "data_bucket_encryption" {
  bucket = aws_s3_bucket.data_bucket.id

  rule {
    apply_server_side_encryption_by_default {
      # Use the AWS Key Management Service algorithm.
      sse_algorithm     = "aws:kms"
      # Reference the ARN of the previously defined KMS key.
      kms_master_key_id = aws_kms_key.s3_key.arn
    }
    # Security: Enable bucket key to reduce requests to KMS and lower costs, without compromising security.
    bucket_key_enabled = true
  }
}

# Security: Enable server access logging for audit and monitoring purposes.
resource "aws_s3_bucket_logging" "data_bucket_logging" {
  bucket = aws_s3_bucket.data_bucket.id

  target_bucket = aws_s3_bucket.log_bucket.id
  target_prefix = "logs/"
}

# Security: Enforce encryption in transit by denying any requests that are not using HTTPS.
resource "aws_s3_bucket_policy" "data_bucket_policy" {
  bucket = aws_s3_bucket.data_bucket.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "AllowSSLRequestsOnly"
        Effect = "Deny"
        Principal = {
          "AWS" : "*"
        }
        Action = "s3:*"
        Resource = [
          aws_s3_bucket.data_bucket.arn,
          "${aws_s3_bucket.data_bucket.arn}/*",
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
