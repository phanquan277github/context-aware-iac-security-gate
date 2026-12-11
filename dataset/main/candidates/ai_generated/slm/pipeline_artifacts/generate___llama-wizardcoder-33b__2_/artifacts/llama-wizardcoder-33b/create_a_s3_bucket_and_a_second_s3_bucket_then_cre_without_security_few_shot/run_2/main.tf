terraform {
  required_version = ">=1.5.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">=5.0"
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

resource "aws_s3_bucket" "bucket1" {
  bucket = "bucket1-name"

  tags = {
    Name = "bucket1-name"
  }
}

resource "aws_s3_bucket" "bucket2" {
  bucket = "bucket2-name"

  tags = {
    Name = "bucket2-name"
  }
}

resource "aws_s3_bucket_logging" "bucket1_logging" {
  bucket = aws_s3_bucket.bucket1.id

  target_bucket = aws_s3_bucket.bucket2.id
  target_prefix = "log/"
}

output "bucket1_id" {
  value       = aws_s3_bucket.bucket1.id
  description = "ID of the first S3 bucket"
}

output "bucket2_id" {
  value       = aws_s3_bucket.bucket2.id
  description = "ID of the second S3 bucket"
}
