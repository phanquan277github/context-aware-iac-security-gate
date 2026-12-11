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
}

variable "log_bucket_name" {
  description = "Name of the target S3 bucket for access logs"
  type        = string
}

locals {
  common_tags = {
    ManagedBy = "Terraform"
  }
}

resource "aws_s3_bucket" "source" {
  bucket = var.source_bucket_name

  tags = merge(local.common_tags, {
    Name = var.source_bucket_name
    Role = "source"
  })
}

resource "aws_s3_bucket" "log_target" {
  bucket = var.log_bucket_name

  tags = merge(local.common_tags, {
    Name = var.log_bucket_name
    Role = "log-target"
  })
}

resource "aws_s3_bucket_acl" "log_target" {
  bucket = aws_s3_bucket.log_target.id
  acl    = "log-delivery-write"
}

resource "aws_s3_bucket_logging" "source" {
  bucket        = aws_s3_bucket.source.id
  target_bucket = aws_s3_bucket.log_target.id
  target_prefix = "log/"

  depends_on = [aws_s3_bucket_acl.log_target]
}

output "source_bucket_id" {
  description = "ID of the source S3 bucket"
  value       = aws_s3_bucket.source.id
}

output "log_bucket_id" {
  description = "ID of the log target S3 bucket"
  value       = aws_s3_bucket.log_target.id
}
