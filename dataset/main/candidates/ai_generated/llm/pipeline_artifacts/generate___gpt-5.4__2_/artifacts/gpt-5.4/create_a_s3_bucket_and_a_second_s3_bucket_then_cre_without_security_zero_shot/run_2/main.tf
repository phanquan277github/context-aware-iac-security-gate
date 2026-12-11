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
  source_bucket_name = var.source_bucket_name != "" ? var.source_bucket_name : "${var.name_prefix}-source"
  target_bucket_name = var.target_bucket_name != "" ? var.target_bucket_name : "${var.name_prefix}-logs"
}

variable "aws_region" {
  description = "AWS region for resources."
  type        = string
  default     = "us-east-1"
}

variable "name_prefix" {
  description = "Prefix used when generating bucket names if explicit names are not provided."
  type        = string
  default     = "example-s3-logging"
}

variable "source_bucket_name" {
  description = "Name of the source S3 bucket. Leave empty to derive from name_prefix."
  type        = string
  default     = ""
}

variable "target_bucket_name" {
  description = "Name of the target S3 bucket used to store access logs. Leave empty to derive from name_prefix."
  type        = string
  default     = ""
}

resource "aws_s3_bucket" "source" {
  bucket = local.source_bucket_name
}

resource "aws_s3_bucket" "target" {
  bucket = local.target_bucket_name
}

resource "aws_s3_bucket_policy" "target_logging" {
  bucket = aws_s3_bucket.target.id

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
        Resource = "${aws_s3_bucket.target.arn}/log/*"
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
  target_bucket = aws_s3_bucket.target.id
  target_prefix = "log/"

  depends_on = [aws_s3_bucket_policy.target_logging]
}

data "aws_caller_identity" "current" {}

output "source_bucket_name" {
  description = "Name of the source S3 bucket."
  value       = aws_s3_bucket.source.bucket
}

output "target_bucket_name" {
  description = "Name of the target S3 bucket used for logs."
  value       = aws_s3_bucket.target.bucket
}

output "logging_target_prefix" {
  description = "Prefix used for log object keys."
  value       = aws_s3_bucket_logging.source_logging.target_prefix
}
