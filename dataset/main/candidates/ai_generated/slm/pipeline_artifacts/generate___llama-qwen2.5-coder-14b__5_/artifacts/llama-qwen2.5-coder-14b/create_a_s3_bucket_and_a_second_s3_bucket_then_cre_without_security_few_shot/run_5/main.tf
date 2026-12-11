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

variable "bucket_name_main" {
  description = "Name of the main S3 bucket"
  type        = string
}

variable "bucket_name_log" {
  description = "Name of the log S3 bucket"
  type        = string
}

resource "aws_s3_bucket" "main" {
  bucket = var.bucket_name_main

  tags = {
    Name = var.bucket_name_main
  }
}

resource "aws_s3_bucket" "log" {
  bucket = var.bucket_name_log

  tags = {
    Name = var.bucket_name_log
  }
}

resource "aws_s3_bucket_logging" "main" {
  bucket = aws_s3_bucket.main.id

  target_bucket = aws_s3_bucket.log.id
  target_prefix = "log/"
}

output "main_bucket_id" {
  description = "ID of the main S3 bucket"
  value       = aws_s3_bucket.main.id
}

output "log_bucket_id" {
  description = "ID of the log S3 bucket"
  value       = aws_s3_bucket.log.id
}
