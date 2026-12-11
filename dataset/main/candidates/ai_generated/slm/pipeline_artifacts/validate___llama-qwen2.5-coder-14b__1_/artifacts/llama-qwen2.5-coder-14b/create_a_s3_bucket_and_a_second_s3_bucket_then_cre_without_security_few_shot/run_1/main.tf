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

variable "bucket_name" {
  description = "Name of the first S3 bucket"
  type        = string
}

variable "log_bucket_name" {
  description = "Name of the second S3 bucket for logs"
  type        = string
}

resource "aws_s3_bucket" "main" {
  bucket = var.bucket_name

  tags = {
    Name = var.bucket_name
  }
}

resource "aws_s3_bucket" "log_bucket" {
  bucket = var.log_bucket_name

  tags = {
    Name = var.log_bucket_name
  }
}

resource "aws_s3_bucket_logging" "main_logging" {
  bucket = aws_s3_bucket.main.id
  target_bucket = aws_s3_bucket.log_bucket.id
  target_prefix = "log/"

  depends_on = [aws_s3_bucket.log_bucket]
}

output "main_bucket_arn" {
  description = "ARN of the first S3 bucket"
  value       = aws_s3_bucket.main.arn
}

output "log_bucket_arn" {
  description = "ARN of the second S3 bucket for logs"
  value       = aws_s3_bucket.log_bucket.arn
}
