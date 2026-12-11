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
  type        = string
  description = "The AWS region to create resources in."
  default     = "us-east-1"
}

variable "bucket_name" {
  type        = string
  description = "The name of the S3 bucket. Must be globally unique."
  default     = "mybucket"
}

variable "object_lock_mode" {
  type        = string
  description = "The default Object Lock retention mode. Valid values are GOVERNANCE or COMPLIANCE."
  default     = "COMPLIANCE"

  validation {
    condition     = contains(["GOVERNANCE", "COMPLIANCE"], var.object_lock_mode)
    error_message = "The object_lock_mode must be either GOVERNANCE or COMPLIANCE."
  }
}

variable "object_lock_retention_days" {
  type        = number
  description = "The number of days to retain objects for in the bucket."
  default     = 30
}

resource "aws_s3_bucket" "this" {
  bucket = var.bucket_name

  # To enable Object Lock, the bucket must be created with object_lock_enabled = true.
  # This setting can only be enabled during bucket creation and cannot be changed later.
  object_lock_enabled = true

  tags = {
    Name        = var.bucket_name
    Terraform   = "true"
    Environment = "production"
  }
}

# Object Lock requires bucket versioning.
resource "aws_s3_bucket_versioning" "this" {
  bucket = aws_s3_bucket.this.id

  versioning_configuration {
    status = "Enabled"
  }
}

# Configures the default Object Lock retention settings for the bucket.
resource "aws_s3_bucket_object_lock_configuration" "this" {
  bucket = aws_s3_bucket.this.id

  rule {
    default_retention {
      mode = var.object_lock_mode
      days = var.object_lock_retention_days
    }
  }

  # Ensure versioning is enabled before applying object lock configuration.
  depends_on = [
    aws_s3_bucket_versioning.this
  ]
}

output "s3_bucket_id" {
  description = "The ID (name) of the S3 bucket."
  value       = aws_s3_bucket.this.id
}

output "s3_bucket_arn" {
  description = "The ARN of the S3 bucket."
  value       = aws_s3_bucket.this.arn
}

output "s3_bucket_region" {
  description = "The AWS region where the S3 bucket is located."
  value       = aws_s3_bucket.this.region
}
