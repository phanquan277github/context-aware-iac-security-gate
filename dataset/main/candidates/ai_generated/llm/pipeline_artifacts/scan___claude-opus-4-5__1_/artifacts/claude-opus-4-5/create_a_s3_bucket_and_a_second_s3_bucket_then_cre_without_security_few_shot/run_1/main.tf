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

variable "source_bucket_name" {
  description = "Name of the source S3 bucket"
  type        = string
  default     = "my-source-bucket"
}

variable "log_bucket_name" {
  description = "Name of the logging S3 bucket"
  type        = string
  default     = "my-log-bucket"
}

# Source bucket that will have logging enabled
resource "aws_s3_bucket" "source" {
  bucket = var.source_bucket_name

  tags = {
    Name = var.source_bucket_name
  }
}

# Logging bucket to store access logs
resource "aws_s3_bucket" "logs" {
  bucket = var.log_bucket_name

  tags = {
    Name = var.log_bucket_name
  }
}

# Grant S3 logging service permission to write to the log bucket
resource "aws_s3_bucket_policy" "logs" {
  bucket = aws_s3_bucket.logs.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid       = "S3ServerAccessLogsPolicy"
        Effect    = "Allow"
        Principal = {
          Service = "logging.s3.amazonaws.com"
        }
        Action   = "s3:PutObject"
        Resource = "${aws_s3_bucket.logs.arn}/log/*"
        Condition = {
          ArnLike = {
            "aws:SourceArn" = aws_s3_bucket.source.arn
          }
        }
      }
    ]
  })
}

# Enable logging on the source bucket
resource "aws_s3_bucket_logging" "source" {
  bucket = aws_s3_bucket.source.id

  target_bucket = aws_s3_bucket.logs.id
  target_prefix = "log/"

  depends_on = [aws_s3_bucket_policy.logs]
}

output "source_bucket_arn" {
  description = "ARN of the source S3 bucket"
  value       = aws_s3_bucket.source.arn
}

output "log_bucket_arn" {
  description = "ARN of the logging S3 bucket"
  value       = aws_s3_bucket.logs.arn
}
