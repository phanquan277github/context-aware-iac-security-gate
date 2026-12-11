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

variable "primary_bucket_name" {
  description = "Name of the primary S3 bucket"
  type        = string
  default     = "primary-bucket"
}

variable "logging_bucket_name" {
  description = "Name of the S3 bucket for storing logs"
  type        = string
  default     = "logging-bucket"
}

variable "log_prefix" {
  description = "Prefix for log object keys"
  type        = string
  default     = "log/"
}

data "aws_caller_identity" "current" {}

resource "aws_s3_bucket" "logging" {
  bucket = "${var.logging_bucket_name}-${data.aws_caller_identity.current.account_id}"
}

resource "aws_s3_bucket_ownership_controls" "logging" {
  bucket = aws_s3_bucket.logging.id

  rule {
    object_ownership = "BucketOwnerPreferred"
  }
}

resource "aws_s3_bucket_acl" "logging" {
  depends_on = [aws_s3_bucket_ownership_controls.logging]

  bucket = aws_s3_bucket.logging.id
  acl    = "log-delivery-write"
}

resource "aws_s3_bucket" "primary" {
  bucket = "${var.primary_bucket_name}-${data.aws_caller_identity.current.account_id}"
}

resource "aws_s3_bucket_logging" "primary" {
  bucket = aws_s3_bucket.primary.id

  target_bucket = aws_s3_bucket.logging.id
  target_prefix = var.log_prefix
}

output "primary_bucket_id" {
  description = "ID of the primary S3 bucket"
  value       = aws_s3_bucket.primary.id
}

output "primary_bucket_arn" {
  description = "ARN of the primary S3 bucket"
  value       = aws_s3_bucket.primary.arn
}

output "logging_bucket_id" {
  description = "ID of the logging S3 bucket"
  value       = aws_s3_bucket.logging.id
}

output "logging_bucket_arn" {
  description = "ARN of the logging S3 bucket"
  value       = aws_s3_bucket.logging.arn
}

output "log_prefix" {
  description = "Prefix used for log object keys"
  value       = var.log_prefix
}
