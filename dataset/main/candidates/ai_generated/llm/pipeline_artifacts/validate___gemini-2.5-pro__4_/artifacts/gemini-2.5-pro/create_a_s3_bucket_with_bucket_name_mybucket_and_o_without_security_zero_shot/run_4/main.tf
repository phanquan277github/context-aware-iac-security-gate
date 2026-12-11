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
  description = "The AWS region where resources will be created."
  default     = "us-east-1"
}

variable "bucket_name" {
  type        = string
  description = "The name of the S3 bucket. Must be globally unique."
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
  description = "The number of days to retain objects for in the bucket."
  default     = 30
}

# S3 bucket names must be globally unique.
# A random suffix is added to the user-provided name to improve uniqueness.
resource "random_string" "suffix" {
  length  = 8
  special = false
  upper   = false
}

resource "aws_s3_bucket" "this" {
  # The user requested "mybucket", but S3 bucket names must be globally unique.
  # Using a random suffix to avoid conflicts during 'terraform apply'.
  # To use the exact name, remove the random suffix and ensure the name is unique.
  bucket = "${var.bucket_name}-${random_string.suffix.result}"

  # Enabling object lock at creation is required to configure it later.
  # This setting can only be enabled during bucket creation and cannot be disabled later.
  object_lock_enabled = true

  tags = {
    Name        = "S3 Bucket with Object Lock"
    Terraform   = "true"
    Environment = "production"
  }
}

# Object Lock requires bucket versioning to be enabled.
resource "aws_s3_bucket_versioning" "this" {
  bucket = aws_s3_bucket.this.id
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_object_lock_configuration" "this" {
  bucket = aws_s3_bucket.this.id

  # This argument is required and must be set to "Enabled".
  object_lock_enabled = "Enabled"

  rule {
    default_retention {
      mode = var.object_lock_mode
      days = var.object_lock_retention_days
    }
  }

  # Ensure versioning is enabled before applying the object lock configuration.
  depends_on = [
    aws_s3_bucket_versioning.this
  ]
}

output "bucket_id" {
  description = "The ID (name) of the S3 bucket."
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

output "object_lock_configuration_rule" {
  description = "The configured object lock rule for the bucket."
  value       = aws_s3_bucket_object_lock_configuration.this.rule
}
