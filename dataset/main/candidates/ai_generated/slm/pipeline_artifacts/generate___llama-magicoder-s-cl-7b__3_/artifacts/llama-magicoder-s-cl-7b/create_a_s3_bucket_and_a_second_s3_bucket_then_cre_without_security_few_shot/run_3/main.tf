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
  description = "Name of the S3 bucket"
  type        = string
}

resource "aws_s3_bucket" "main" {
  bucket = var.bucket_name

  tags = {
    Name = var.bucket_name
  }
}

resource "aws_s3_bucket" "log" {
  bucket = "${var.bucket_name}-log"

  tags = {
    Name = "${var.bucket_name}-log"
  }
}

resource "aws_s3_bucket_logging" "logging" {
  bucket = aws_s3_bucket.main.id

  logging {
    target_bucket = aws_s3_bucket.log.id
    target_prefix = "log/"
  }
}

output "bucket_arn" {
  description = "ARN of the S3 bucket"
  value       = aws_s3_bucket.main.arn
}
