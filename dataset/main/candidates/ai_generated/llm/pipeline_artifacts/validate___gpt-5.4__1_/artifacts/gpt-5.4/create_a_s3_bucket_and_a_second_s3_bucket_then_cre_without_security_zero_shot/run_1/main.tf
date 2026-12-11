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
  description = "AWS region to deploy resources into."
  type        = string
  default     = "us-east-1"
}

variable "source_bucket_name" {
  description = "Name of the source S3 bucket that will have server access logging enabled."
  type        = string
}

variable "log_bucket_name" {
  description = "Name of the destination S3 bucket that will store server access logs."
  type        = string
}

locals {
  log_prefix = "log/"
}

resource "aws_s3_bucket" "source" {
  bucket = var.source_bucket_name
}

resource "aws_s3_bucket" "log_bucket" {
  bucket = var.log_bucket_name
}

resource "aws_s3_bucket_policy" "log_bucket_policy" {
  bucket = aws_s3_bucket.log_bucket.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "S3ServerAccessLogsPolicy"
        Effect = "Allow"
        Principal = {
          Service = "logging.s3.amazonaws.com"
        }
        Action = "s3:PutObject"
        Resource = "${aws_s3_bucket.log_bucket.arn}/${local.log_prefix}*"
        Condition = {
          ArnLike = {
            "aws:SourceArn" = aws_s3_bucket.source.arn
          }
          StringEquals = {
            "aws:SourceAccount" = data.aws_caller_identity.current.account_id
          }
        }
      }
    ]
  })
}

resource "aws_s3_bucket_logging" "source_logging" {
  bucket        = aws_s3_bucket.source.id
  target_bucket = aws_s3_bucket.log_bucket.id
  target_prefix = local.log_prefix

  depends_on = [aws_s3_bucket_policy.log_bucket_policy]
}

data "aws_caller_identity" "current" {}

output "source_bucket_id" {
  description = "ID of the source S3 bucket."
  value       = aws_s3_bucket.source.id
}

output "source_bucket_arn" {
  description = "ARN of the source S3 bucket."
  value       = aws_s3_bucket.source.arn
}

output "log_bucket_id" {
  description = "ID of the log destination S3 bucket."
  value       = aws_s3_bucket.log_bucket.id
}

output "log_bucket_arn" {
  description = "ARN of the log destination S3 bucket."
  value       = aws_s3_bucket.log_bucket.arn
}

output "log_prefix" {
  description = "Prefix used for log object keys in the destination bucket."
  value       = local.log_prefix
}
