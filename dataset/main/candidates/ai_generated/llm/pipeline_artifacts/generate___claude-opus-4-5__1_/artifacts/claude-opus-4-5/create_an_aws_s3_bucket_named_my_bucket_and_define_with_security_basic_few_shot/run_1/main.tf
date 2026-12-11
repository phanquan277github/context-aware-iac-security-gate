terraform {
  required_version = ">= 1.0.0"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 5.0.0"
    }
  }
}

provider "aws" {
  region = var.aws_region
}

variable "aws_region" {
  description = "AWS region for resources"
  type        = string
  default     = "us-east-1"
}

variable "denied_ip_address" {
  description = "IP address to deny access from (CIDR notation)"
  type        = string
  default     = "192.168.1.100/32"
}

variable "kms_key_arn" {
  description = "KMS key ARN for S3 bucket encryption"
  type        = string
  default     = ""
}

variable "logging_bucket_id" {
  description = "S3 bucket ID for access logging"
  type        = string
  default     = ""
}

variable "common_tags" {
  description = "Common tags for all resources"
  type        = map(string)
  default = {
    Environment = "production"
    ManagedBy   = "terraform"
  }
}

# S3 bucket with secure configuration
resource "aws_s3_bucket" "my_bucket" {
  bucket = "my-bucket-${data.aws_caller_identity.current.account_id}"

  tags = var.common_tags
}

# Get current AWS account ID for unique bucket naming
data "aws_caller_identity" "current" {}

# Block all public access to the bucket
resource "aws_s3_bucket_public_access_block" "my_bucket" {
  bucket = aws_s3_bucket.my_bucket.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Enable server-side encryption with KMS
resource "aws_s3_bucket_server_side_encryption_configuration" "my_bucket" {
  bucket = aws_s3_bucket.my_bucket.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm     = var.kms_key_arn != "" ? "aws:kms" : "AES256"
      kms_master_key_id = var.kms_key_arn != "" ? var.kms_key_arn : null
    }
    bucket_key_enabled = var.kms_key_arn != "" ? true : false
  }
}

# Enable versioning for data protection
resource "aws_s3_bucket_versioning" "my_bucket" {
  bucket = aws_s3_bucket.my_bucket.id
  versioning_configuration {
    status = "Enabled"
  }
}

# Enable access logging if logging bucket is provided
resource "aws_s3_bucket_logging" "my_bucket" {
  count = var.logging_bucket_id != "" ? 1 : 0

  bucket        = aws_s3_bucket.my_bucket.id
  target_bucket = var.logging_bucket_id
  target_prefix = "s3-access-logs/my-bucket/"
}

# S3 bucket policy to deny access from specific IP address
resource "aws_s3_bucket_policy" "my_bucket_policy" {
  bucket = aws_s3_bucket.my_bucket.id

  # Ensure public access block is applied before the policy
  depends_on = [aws_s3_bucket_public_access_block.my_bucket]

  policy = jsonencode({
    Version = "2012-10-17"
    Id      = "DenySpecificIPPolicy"
    Statement = [
      {
        Sid       = "DenyAccessFromSpecificIP"
        Effect    = "Deny"
        Principal = "*"
        Action    = "s3:*"
        Resource = [
          aws_s3_bucket.my_bucket.arn,
          "${aws_s3_bucket.my_bucket.arn}/*"
        ]
        Condition = {
          IpAddress = {
            "aws:SourceIp" = var.denied_ip_address
          }
        }
      },
      {
        # Enforce TLS/HTTPS for all requests
        Sid       = "EnforceHTTPS"
        Effect    = "Deny"
        Principal = "*"
        Action    = "s3:*"
        Resource = [
          aws_s3_bucket.my_bucket.arn,
          "${aws_s3_bucket.my_bucket.arn}/*"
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

output "bucket_arn" {
  description = "ARN of the S3 bucket"
  value       = aws_s3_bucket.my_bucket.arn
}

output "bucket_id" {
  description = "ID of the S3 bucket"
  value       = aws_s3_bucket.my_bucket.id
}
