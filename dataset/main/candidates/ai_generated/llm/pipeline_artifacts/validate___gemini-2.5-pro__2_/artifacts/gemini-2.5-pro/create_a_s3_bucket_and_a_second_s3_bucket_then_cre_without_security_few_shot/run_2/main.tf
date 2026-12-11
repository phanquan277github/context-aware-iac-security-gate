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
  description = "AWS region for resources"
  type        = string
  default     = "us-east-1"
}

variable "source_bucket_prefix" {
  description = "Prefix for the source S3 bucket name. A random suffix will be appended."
  type        = string
  default     = "my-app-source-bucket"
}

variable "log_bucket_prefix" {
  description = "Prefix for the logging S3 bucket name. A random suffix will be appended."
  type        = string
  default     = "my-app-logs-bucket"
}

variable "log_file_prefix" {
  description = "Prefix for the log object keys in the target bucket"
  type        = string
  default     = "log/"
}

# A random string to ensure globally unique bucket names
resource "random_string" "suffix" {
  length  = 8
  special = false
  upper   = false
}

# The primary S3 bucket for which logging will be enabled
resource "aws_s3_bucket" "source" {
  bucket = "${var.source_bucket_prefix}-${random_string.suffix.result}"

  tags = {
    Name = "Source Bucket"
  }
}

# The S3 bucket that will store the server access logs
resource "aws_s3_bucket" "logging_target" {
  bucket = "${var.log_bucket_prefix}-${random_string.suffix.result}"

  tags = {
    Name = "Logging Target Bucket"
  }
}

# Grant Log Delivery group permissions to write to the logging bucket
resource "aws_s3_bucket_acl" "logging_target_acl" {
  bucket = aws_s3_bucket.logging_target.id
  acl    = "log-delivery-write"
}

# Enable server access logging on the source bucket
resource "aws_s3_bucket_logging" "source_logging" {
  bucket = aws_s3_bucket.source.id

  target_bucket = aws_s3_bucket.logging_target.id
  target_prefix = var.log_file_prefix

  # Ensure the ACL is applied to the target bucket before enabling logging
  depends_on = [
    aws_s3_bucket_acl.logging_target_acl
  ]
}

output "source_bucket_name" {
  description = "The name of the source S3 bucket"
  value       = aws_s3_bucket.source.id
}

output "logging_target_bucket_name" {
  description = "The name of the S3 bucket used for storing logs"
  value       = aws_s3_bucket.logging_target.id
}
