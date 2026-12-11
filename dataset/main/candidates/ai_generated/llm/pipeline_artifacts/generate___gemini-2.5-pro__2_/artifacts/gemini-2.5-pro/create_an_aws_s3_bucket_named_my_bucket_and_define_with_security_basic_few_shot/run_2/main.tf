terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
}

provider "aws" {
  region = var.aws_region
}

# --- Variables ---
variable "bucket_name" {
  description = "The name for the S3 bucket. Must be globally unique."
  type        = string
  default     = "my-bucket-20230927-unique-id" # NOTE: Change to a globally unique name
}

variable "kms_key_arn" {
  description = "ARN of the KMS key for S3 bucket encryption."
  type        = string
  # Example: "arn:aws:kms:us-east-1:111122223333:key/your-kms-key-id"
}

variable "logging_bucket_id" {
  description = "The ID of the S3 bucket where access logs will be stored."
  type        = string
}

variable "denied_ip_address" {
  description = "The specific IP address (CIDR notation) to deny access from."
  type        = string
  default     = "203.0.113.10/32"
}

variable "aws_region" {
  description = "AWS region for the resources."
  type        = string
  default     = "us-east-1"
}

# --- S3 Bucket and Security Controls ---

resource "aws_s3_bucket" "main" {
  bucket = var.bucket_name
}

# Security Control: Block all public access to the bucket
resource "aws_s3_bucket_public_access_block" "main" {
  bucket = aws_s3_bucket.main.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Security Control: Enable server-side encryption with a customer-managed KMS key
resource "aws_s3_bucket_server_side_encryption_configuration" "main" {
  bucket = aws_s3_bucket.main.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm     = "aws:kms"
      kms_master_key_id = var.kms_key_arn
    }
    bucket_key_enabled = true # Reduces KMS costs and improves performance
  }
}

# Security Control: Enable access logging for audit and security analysis
resource "aws_s3_bucket_logging" "main" {
  bucket = aws_s3_bucket.main.id

  target_bucket = var.logging_bucket_id
  target_prefix = "s3-access-logs/${var.bucket_name}/"
}

# Security Control: Enable versioning to protect against accidental deletion/modification
resource "aws_s3_bucket_versioning" "main" {
  bucket = aws_s3_bucket.main.id
  versioning_configuration {
    status = "Enabled"
  }
}

# Security Control: Apply a bucket policy to deny access from a specific IP
resource "aws_s3_bucket_policy" "main" {
  bucket = aws_s3_bucket.main.id

  policy = jsonencode({
    Version = "2012-10-17"
    Id      = "DenyAccessFromSpecificIP"
    Statement = [
      {
        Sid       = "DenySpecificIPAddress"
        Effect    = "Deny"
        Principal = "*" # This applies to all principals
        Action    = "s3:*"
        Resource = [
          aws_s3_bucket.main.arn,
          "${aws_s3_bucket.main.arn}/*" # Policy applies to the bucket and all objects within it
        ]
        Condition = {
          IpAddress = {
            "aws:SourceIp" = var.denied_ip_address
          }
        }
      }
    ]
  })
}
