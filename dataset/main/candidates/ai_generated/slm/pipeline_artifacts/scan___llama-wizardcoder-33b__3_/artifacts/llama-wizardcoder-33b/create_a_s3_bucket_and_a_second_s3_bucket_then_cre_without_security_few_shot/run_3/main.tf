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

variable "first_bucket_name" {
  description = "Name of the first S3 bucket"
  type        = string
}

variable "second_bucket_name" {
  description = "Name of the second S3 bucket"
  type        = string
}

resource "aws_s3_bucket" "first_bucket" {
  bucket = var.first_bucket_name

  tags = {
    Name = var.first_bucket_name
  }
}

resource "aws_s3_bucket" "second_bucket" {
  bucket = var.second_bucket_name

  tags = {
    Name = var.second_bucket_name
  }
}

resource "aws_s3_bucket_acl" "log_bucket" {
  bucket = aws_s3_bucket.second_bucket.id
  acl    = "log-delivery-write"
}

resource "aws_s3_bucket_logging" "first_bucket_logging" {
  bucket = aws_s3_bucket.first_bucket.id

  target_bucket = aws_s3_bucket.second_bucket.id
  target_prefix = "log/"
}

output "first_bucket_id" {
  description = "ID of the first S3 bucket"
  value       = aws_s3_bucket.first_bucket.id
}

output "second_bucket_id" {
  description = "ID of the second S3 bucket"
  value       = aws_s3_bucket.second_bucket.id
}
