terraform {
  required_version = ">= 1.5.0"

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
  region = var.aws_region
}

variable "aws_region" {
  type        = string
  description = "The AWS region where resources will be created."
  default     = "us-east-1"
}

variable "bucket_prefix" {
  type        = string
  description = "Prefix for the S3 bucket name. A random suffix will be appended to ensure uniqueness."
  default     = "mybucket"
}

variable "object_lock_mode" {
  type        = string
  description = "The object lock retention mode. Valid values are GOVERNANCE or COMPLIANCE."
  default     = "GOVERNANCE"

  validation {
    condition     = contains(["GOVERNANCE", "COMPLIANCE"], var.object_lock_mode)
    error_message = "The object_lock_mode must be either GOVERNANCE or COMPLIANCE."
  }
}

variable "object_lock_retention_days" {
  type        = number
  description = "The number of days to retain objects for under the default object lock configuration."
  default     = 30
}

variable "tags" {
  type        = map(string)
  description = "A map of tags to assign to the S3 bucket."
  default = {
    Terraform   = "true"
    Environment = "production"
  }
}

resource "random_string" "suffix" {
  length  = 8
  special = false
  upper   = false
}

resource "aws_s3_bucket" "this" {
  bucket               = "${var.bucket_prefix}-${random_string.suffix.result}"
  object_lock_enabled  = true
  tags                 = var.tags
}

resource "aws_s3_bucket_versioning" "this" {
  bucket = aws_s3_bucket.this.id
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_object_lock_configuration" "this" {
  bucket = aws_s3_bucket.this.id

  rule {
    default_retention {
      mode = var.object_lock_mode
      days = var.object_lock_retention_days
    }
  }

  # This depends on versioning being enabled first.
  depends_on = [aws_s3_bucket_versioning.this]
}

output "s3_bucket_id" {
  description = "The ID (name) of the S3 bucket."
  value       = aws_s3_bucket.this.id
}

output "s3_bucket_arn" {
  description = "The ARN of the S3 bucket."
  value       = aws_s3_bucket.this.arn
}

output "s3_bucket_object_lock_configuration" {
  description = "The object lock configuration for the bucket."
  value       = aws_s3_bucket_object_lock_configuration.this
}
