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
  description = "AWS region to deploy resources into."
  default     = "us-east-1"
}

variable "source_bucket_name" {
  type        = string
  description = "Name of the source S3 bucket that will send access logs."
}

variable "log_bucket_name" {
  type        = string
  description = "Name of the destination S3 bucket that will store access logs."
}

locals {
  log_prefix = "log/"
}

resource "aws_s3_bucket" "source" {
  bucket = var.source_bucket_name
}

resource "aws_s3_bucket" "log_target" {
  bucket = var.log_bucket_name
}

resource "aws_s3_bucket_policy" "log_target" {
  bucket = aws_s3_bucket.log_target.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "AllowS3ServerAccessLogsPolicy"
        Effect = "Allow"
        Principal = {
          Service = "logging.s3.amazonaws.com"
        }
        Action   = "s3:PutObject"
        Resource = "${aws_s3_bucket.log_target.arn}/${local.log_prefix}*"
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
  target_bucket = aws_s3_bucket.log_target.id
  target_prefix = local.log_prefix

  depends_on = [aws_s3_bucket_policy.log_target]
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
  value       = aws_s3_bucket.log_target.id
}

output "log_bucket_arn" {
  description = "ARN of the log destination S3 bucket."
  value       = aws_s3_bucket.log_target.arn
}

output "log_prefix" {
  description = "Prefix used for S3 access log objects."
  value       = local.log_prefix
}
