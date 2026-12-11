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
  region = var.region
}

variable "region" {
  description = "The AWS region where the resources will be created."
  type        = string
  default     = "us-east-1"
}

variable "bucket_name" {
  description = "The name of the S3 bucket. This must be globally unique."
  type        = string
  default     = "my-unique-object-lock-bucket-example"
}

variable "object_lock_retention_mode" {
  description = "The default Object Lock retention mode. Valid values are GOVERNANCE or COMPLIANCE."
  type        = string
  default     = "GOVERNANCE"

  validation {
    condition     = contains(["GOVERNANCE", "COMPLIANCE"], var.object_lock_retention_mode)
    error_message = "The object_lock_retention_mode must be either GOVERNANCE or COMPLIANCE."
  }
}

variable "object_lock_retention_days" {
  description = "The number of days to retain objects for in the default retention policy."
  type        = number
  default     = 30
}

resource "aws_s3_bucket" "this" {
  bucket = var.bucket_name

  # To enable object lock, versioning must be enabled.
  # The aws_s3_bucket_versioning resource must be used.
  object_lock_enabled = true

  # It's a best practice to prevent accidental deletion of a state-managed S3 bucket.
  lifecycle {
    prevent_destroy = true
  }
}

# Versioning is a prerequisite for Object Lock.
# It must be enabled before the object lock configuration can be applied.
resource "aws_s3_bucket_versioning" "this" {
  bucket = aws_s3_bucket.this.id
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_object_lock_configuration" "this" {
  bucket = aws_s3_bucket.this.id

  object_lock_enabled = "Enabled"

  rule {
    default_retention {
      mode = var.object_lock_retention_mode
      days = var.object_lock_retention_days
    }
  }

  # This depends on versioning being enabled first.
  depends_on = [
    aws_s3_bucket_versioning.this
  ]
}

output "bucket_id" {
  description = "The name (ID) of the S3 bucket."
  value       = aws_s3_bucket.this.id
}

output "bucket_arn" {
  description = "The ARN of the S3 bucket."
  value       = aws_s3_bucket.this.arn
}

output "bucket_region" {
  description = "The AWS region where the S3 bucket resides."
  value       = aws_s3_bucket.this.region
}
