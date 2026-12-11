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
  description = "AWS region for all resources."
  type        = string
  default     = "us-east-1"
}

variable "bucket_name" {
  description = "Name of the S3 bucket. Must be globally unique."
  type        = string
  default     = "mybucket"
}

variable "object_lock_retention_days" {
  description = "The default number of days to retain objects in the bucket."
  type        = number
  default     = 30
}

# Create an S3 bucket with Object Lock enabled.
# Note: Versioning will be enabled by the aws_s3_bucket_versioning resource, which is a prerequisite for Object Lock.
resource "aws_s3_bucket" "main" {
  bucket = var.bucket_name
  object_lock_enabled = true

  tags = {
    Name        = var.bucket_name
    Project     = "S3-Object-Lock-Example"
    ManagedBy   = "Terraform"
  }
}

# Object Lock requires bucket versioning.
resource "aws_s3_bucket_versioning" "main" {
  bucket = aws_s3_bucket.main.id

  versioning_configuration {
    status = "Enabled"
  }
}

# Configure the Object Lock settings for the bucket.
resource "aws_s3_bucket_object_lock_configuration" "main" {
  bucket = aws_s3_bucket.main.id

  rule {
    default_retention {
      mode = "COMPLIANCE"
      days = var.object_lock_retention_days
    }
  }

  # Explicitly depend on the versioning configuration to ensure order of operations.
  depends_on = [
    aws_s3_bucket_versioning.main
  ]
}

output "bucket_id" {
  description = "The ID (name) of the S3 bucket."
  value       = aws_s3_bucket.main.id
}

output "bucket_arn" {
  description = "The ARN of the S3 bucket."
  value       = aws_s3_bucket.main.arn
}

output "bucket_object_lock_enabled" {
  description = "Indicates whether Object Lock is enabled for the bucket."
  value       = aws_s3_bucket.main.object_lock_enabled
}
