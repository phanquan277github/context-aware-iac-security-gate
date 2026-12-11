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
  region = "us-west-2"
}

variable "bucket_name" {
  description = "The name of the first S3 bucket"
  type        = string
}

variable "log_bucket_name" {
  description = "The name of the second S3 bucket for storing logs"
  type        = string
}

resource "aws_s3_bucket" "main_bucket" {
  bucket = var.bucket_name
  acl    = "private"
}

resource "aws_s3_bucket" "log_bucket" {
  bucket = var.log_bucket_name
  acl    = "private"
}

resource "aws_s3_bucket_logging" "logging" {
  bucket = aws_s3_bucket.main_bucket.bucket

  target_bucket = aws_s3_bucket.log_bucket.bucket
  target_prefix = "log/"
}

output "main_bucket_name" {
  description = "The name of the main S3 bucket"
  value       = aws_s3_bucket.main_bucket.bucket
}

output "log_bucket_name" {
  description = "The name of the log S3 bucket"
  value       = aws_s3_bucket.log_bucket.bucket
}

output "log_bucket_arn" {
  description = "The ARN of the log S3 bucket"
  value       = aws_s3_bucket.log_bucket.arn
}
