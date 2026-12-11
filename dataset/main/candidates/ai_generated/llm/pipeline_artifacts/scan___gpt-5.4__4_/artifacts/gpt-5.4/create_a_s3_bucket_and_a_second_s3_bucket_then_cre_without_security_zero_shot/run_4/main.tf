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

locals {
  source_bucket_name = var.source_bucket_name != "" ? var.source_bucket_name : "${var.project_name}-source-${random_id.bucket_suffix.hex}"
  log_bucket_name    = var.log_bucket_name != "" ? var.log_bucket_name : "${var.project_name}-logs-${random_id.bucket_suffix.hex}"
}

variable "aws_region" {
  description = "AWS region for all resources."
  type        = string
  default     = "us-east-1"
}

variable "project_name" {
  description = "Project name used as a prefix when generating bucket names."
  type        = string
  default     = "example"
}

variable "source_bucket_name" {
  description = "Name of the source S3 bucket. Leave empty to generate a unique name."
  type        = string
  default     = ""
}

variable "log_bucket_name" {
  description = "Name of the destination S3 bucket for access logs. Leave empty to generate a unique name."
  type        = string
  default     = ""
}

resource "random_id" "bucket_suffix" {
  byte_length = 4
}

resource "aws_s3_bucket" "source" {
  bucket = local.source_bucket_name
}

resource "aws_s3_bucket" "logs" {
  bucket = local.log_bucket_name
}

resource "aws_s3_bucket_acl" "logs" {
  bucket = aws_s3_bucket.logs.id
  acl    = "log-delivery-write"
}

resource "aws_s3_bucket_logging" "source_logging" {
  bucket        = aws_s3_bucket.source.id
  target_bucket = aws_s3_bucket.logs.id
  target_prefix = "log/"

  depends_on = [aws_s3_bucket_acl.logs]
}

output "source_bucket_name" {
  description = "Name of the source S3 bucket."
  value       = aws_s3_bucket.source.bucket
}

output "log_bucket_name" {
  description = "Name of the log destination S3 bucket."
  value       = aws_s3_bucket.logs.bucket
}

output "logging_target_prefix" {
  description = "Prefix used for access log objects."
  value       = aws_s3_bucket_logging.source_logging.target_prefix
}
