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

variable "bucket1_name" {
  description = "Name of the first S3 bucket"
  type        = string
}

variable "bucket2_name" {
  description = "Name of the second S3 bucket"
  type        = string
}

resource "aws_s3_bucket" "bucket1" {
  bucket = var.bucket1_name

  tags = {
    Name = var.bucket1_name
  }
}

resource "aws_s3_bucket" "bucket2" {
  bucket = var.bucket2_name

  tags = {
    Name = var.bucket2_name
  }
}

resource "aws_s3_bucket_logging" "logging" {
  bucket = aws_s3_bucket.bucket1.id

  target_bucket = aws_s3_bucket.bucket2.id
  target_prefix = "log/"
}

output "bucket1_arn" {
  description = "ARN of the first S3 bucket"
  value       = aws_s3_bucket.bucket1.arn
}

output "bucket2_arn" {
  description = "ARN of the second S3 bucket"
  value       = aws_s3_bucket.bucket2.arn
}
