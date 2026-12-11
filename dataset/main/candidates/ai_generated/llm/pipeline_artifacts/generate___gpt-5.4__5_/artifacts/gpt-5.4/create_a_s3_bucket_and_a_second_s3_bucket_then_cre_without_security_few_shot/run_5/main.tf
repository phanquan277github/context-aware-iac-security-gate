terraform {
  required_version = ">= 1.5.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 5.0"
    }
    random = {
      source  = "hashicorp/random"
      version = ">= 3.5"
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

variable "name_prefix" {
  description = "Prefix used for naming S3 buckets"
  type        = string
  default     = "example-s3-logging"
}

resource "random_id" "suffix" {
  byte_length = 4
}

locals {
  source_bucket_name = lower("${var.name_prefix}-source-${random_id.suffix.hex}")
  log_bucket_name    = lower("${var.name_prefix}-logs-${random_id.suffix.hex}")

  common_tags = {
    ManagedBy = "Terraform"
    Project   = "s3-logging-example"
  }
}

resource "aws_s3_bucket" "source" {
  bucket = local.source_bucket_name

  tags = merge(local.common_tags, {
    Name = local.source_bucket_name
  })
}

resource "aws_s3_bucket" "logs" {
  bucket = local.log_bucket_name

  tags = merge(local.common_tags, {
    Name = local.log_bucket_name
  })
}

resource "aws_s3_bucket_policy" "logs" {
  bucket = aws_s3_bucket.logs.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "S3ServerAccessLogsPolicy"
        Effect = "Allow"
        Principal = {
          Service = "logging.s3.amazonaws.com"
        }
        Action   = "s3:PutObject"
        Resource = "${aws_s3_bucket.logs.arn}/log/*"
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

resource "aws_s3_bucket_logging" "source" {
  bucket        = aws_s3_bucket.source.id
  target_bucket = aws_s3_bucket.logs.id
  target_prefix = "log/"

  depends_on = [aws_s3_bucket_policy.logs]
}

data "aws_caller_identity" "current" {}

output "source_bucket_name" {
  description = "Name of the source S3 bucket"
  value       = aws_s3_bucket.source.bucket
}

output "log_bucket_name" {
  description = "Name of the log destination S3 bucket"
  value       = aws_s3_bucket.logs.bucket
}
