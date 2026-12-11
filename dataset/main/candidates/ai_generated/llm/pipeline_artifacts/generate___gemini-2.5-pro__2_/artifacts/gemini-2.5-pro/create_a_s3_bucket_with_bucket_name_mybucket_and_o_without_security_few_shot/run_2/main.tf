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
  description = "AWS region for resources"
  type        = string
  default     = "us-east-1"
}

variable "bucket_name" {
  description = "Name of the S3 bucket. Must be globally unique."
  type        = string
  default     = "mybucket"
}

variable "object_lock_retention_days" {
  description = "Number of days for the default object lock retention period."
  type        = number
  default     = 30
}

variable "object_lock_mode" {
  description = "The default object lock retention mode. Valid values are GOVERNANCE or COMPLIANCE."
  type        = string
  default     = "GOVERNANCE"
  validation {
    condition     = contains(["GOVERNANCE", "COMPLIANCE"], var.object_lock_mode)
    error_message = "The object_lock_mode must be either GOVERNANCE or COMPLIANCE."
  }
}

resource "random_string" "suffix" {
  length  = 8
  special = false
  upper   = false
}

# S3 bucket with Object Lock enabled. Note that this cannot be disabled after creation.
resource "aws_s3_bucket" "main" {
  bucket = "${var.bucket_name}-${random_string.suffix.result}"

  # Enabling object lock at bucket creation is a prerequisite for object lock configuration.
  object_lock_enabled = true

  tags = {
    Name        = "${var.bucket_name}-${random_string.suffix.result}"
    Terraform   = "true"
    Object-Lock = "enabled"
  }
}

# Object Lock requires bucket versioning to be enabled.
resource "aws_s3_bucket_versioning" "main" {
  bucket = aws_s3_bucket.main.id

  versioning_configuration {
    status = "Enabled"
  }
}

# Configure the default Object Lock settings for the bucket.
resource "aws_s3_bucket_object_lock_configuration" "main" {
  bucket = aws_s3_bucket.main.id

  rule {
    default_retention {
      mode = var.object_lock_mode
      days = var.object_lock_retention_days
    }
  }

  # Ensure versioning is enabled before applying object lock configuration.
  depends_on = [aws_s3_bucket_versioning.main]
}

output "bucket_id" {
  description = "The ID (name) of the S3 bucket."
  value       = aws_s3_bucket.main.id
}

output "bucket_arn" {
  description = "The ARN of the S3 bucket."
  value       = aws_s3_bucket.main.arn
}

output "object_lock_configuration" {
  description = "The configured object lock rule."
  value       = aws_s3_bucket_object_lock_configuration.main.rule
}
