terraform {
  required_version = ">= 1.5.0"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 5.0"
    }
  }
}

provider "aws" {
  region = var.aws_region
}

variable "aws_region" {
  description = "AWS region for the resources."
  type        = string
  default     = "us-east-1"
}

variable "bucket_name" {
  description = "The name of the S3 bucket. Must be globally unique."
  type        = string
  default     = "mybucket"
}

variable "object_lock_retention_days" {
  description = "The number of days for the default retention period."
  type        = number
  default     = 30
}

# Create an S3 bucket with Object Lock enabled.
# Note: Once enabled, Object Lock cannot be disabled for this bucket.
resource "aws_s3_bucket" "main" {
  bucket = var.bucket_name

  # This argument is required to be able to configure object lock.
  object_lock_enabled = true

  tags = {
    Name        = var.bucket_name
    Terraform   = "true"
    Object-Lock = "Enabled"
  }
}

# Apply an Object Lock configuration to the S3 bucket.
# This requires versioning to be enabled on the bucket, which is done automatically
# when `object_lock_enabled` is set to true on the aws_s3_bucket resource.
resource "aws_s3_bucket_object_lock_configuration" "main" {
  bucket = aws_s3_bucket.main.id

  rule {
    default_retention {
      mode = "COMPLIANCE"
      days = var.object_lock_retention_days
    }
  }
}

output "bucket_id" {
  description = "The ID (name) of the S3 bucket."
  value       = aws_s3_bucket.main.id
}

output "bucket_arn" {
  description = "The ARN of the S3 bucket."
  value       = aws_s3_bucket.main.arn
}
