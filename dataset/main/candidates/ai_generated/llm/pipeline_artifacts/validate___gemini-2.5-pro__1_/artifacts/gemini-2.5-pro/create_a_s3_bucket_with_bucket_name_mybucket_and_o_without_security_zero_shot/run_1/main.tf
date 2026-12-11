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
  description = "The AWS region where resources will be created."
  type        = string
  default     = "us-east-1"
}

variable "bucket_name" {
  description = "The name of the S3 bucket. This must be globally unique."
  type        = string
  default     = "mybucket" # Note: This default name is unlikely to be available. Please provide a unique name.
}

variable "object_lock_mode" {
  description = "The default Object Lock retention mode. Valid values are GOVERNANCE or COMPLIANCE."
  type        = string
  default     = "COMPLIANCE"

  validation {
    condition     = contains(["GOVERNANCE", "COMPLIANCE"], var.object_lock_mode)
    error_message = "The object_lock_mode must be either GOVERNANCE or COMPLIANCE."
  }
}

variable "object_lock_retention_days" {
  description = "The number of days for the default Object Lock retention period."
  type        = number
  default     = 30

  validation {
    condition     = var.object_lock_retention_days > 0
    error_message = "The object_lock_retention_days must be a positive integer."
  }
}

resource "aws_s3_bucket" "object_lock_bucket" {
  bucket = var.bucket_name

  # Enabling object_lock_enabled at creation is required to use Object Lock.
  # This setting cannot be changed after the bucket is created.
  # It also implicitly enables versioning on the bucket.
  object_lock_enabled = true

  tags = {
    Name = var.bucket_name
  }
}

resource "aws_s3_bucket_object_lock_configuration" "this" {
  bucket = aws_s3_bucket.object_lock_bucket.id

  rule {
    default_retention {
      mode = var.object_lock_mode
      days = var.object_lock_retention_days
    }
  }
}

output "bucket_id" {
  description = "The ID (name) of the S3 bucket."
  value       = aws_s3_bucket.object_lock_bucket.id
}

output "bucket_arn" {
  description = "The ARN of the S3 bucket."
  value       = aws_s3_bucket.object_lock_bucket.arn
}

output "object_lock_configuration_rule" {
  description = "The configured object lock rule for the bucket."
  value       = aws_s3_bucket_object_lock_configuration.this.rule
}
