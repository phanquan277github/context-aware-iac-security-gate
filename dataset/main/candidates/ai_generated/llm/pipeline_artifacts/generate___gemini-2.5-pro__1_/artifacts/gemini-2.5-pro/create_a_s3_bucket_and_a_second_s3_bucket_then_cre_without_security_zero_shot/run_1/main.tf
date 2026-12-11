terraform {
  required_version = ">= 1.5.0"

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

variable "aws_region" {
  description = "The AWS region where resources will be created."
  type        = string
  default     = "us-east-1"
}

variable "primary_bucket_name" {
  description = "The name of the primary S3 bucket. Must be globally unique."
  type        = string
}

variable "logging_bucket_name" {
  description = "The name of the S3 bucket to store server access logs. Must be globally unique."
  type        = string
}

variable "log_file_prefix" {
  description = "The prefix for the log object keys stored in the logging bucket."
  type        = string
  default     = "log/"
}

variable "tags" {
  description = "A map of tags to apply to the resources."
  type        = map(string)
  default     = {}
}

################################################################################
# Primary S3 Bucket
################################################################################

resource "aws_s3_bucket" "primary" {
  bucket = var.primary_bucket_name
  tags   = var.tags
}

resource "aws_s3_bucket_public_access_block" "primary" {
  bucket = aws_s3_bucket.primary.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

################################################################################
# Logging S3 Bucket and Configuration
################################################################################

resource "aws_s3_bucket" "logging" {
  bucket = var.logging_bucket_name
  tags   = var.tags
}

resource "aws_s3_bucket_public_access_block" "logging" {
  bucket = aws_s3_bucket.logging.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# S3 server access logging requires the target bucket to have ACLs disabled
# by setting object ownership to 'BucketOwnerEnforced'.
resource "aws_s3_bucket_ownership_controls" "logging" {
  bucket = aws_s3_bucket.logging.id

  rule {
    object_ownership = "BucketOwnerEnforced"
  }
}

################################################################################
# Bucket Logging Resource
################################################################################

resource "aws_s3_bucket_logging" "primary_logging_configuration" {
  bucket = aws_s3_bucket.primary.id

  target_bucket = aws_s3_bucket.logging.id
  target_prefix = var.log_file_prefix

  # Explicitly depend on the ownership controls for the target bucket
  # to ensure they are applied before the logging configuration is enabled.
  depends_on = [
    aws_s3_bucket_ownership_controls.logging
  ]
}

################################################################################
# Outputs
################################################################################

output "primary_bucket_id" {
  description = "The ID (name) of the primary S3 bucket."
  value       = aws_s3_bucket.primary.id
}

output "primary_bucket_arn" {
  description = "The ARN of the primary S3 bucket."
  value       = aws_s3_bucket.primary.arn
}

output "logging_bucket_id" {
  description = "The ID (name) of the S3 bucket used for logging."
  value       = aws_s3_bucket.logging.id
}

output "logging_bucket_arn" {
  description = "The ARN of the S3 bucket used for logging."
  value       = aws_s3_bucket.logging.arn
}
