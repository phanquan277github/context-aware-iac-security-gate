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

variable "bucket_suffix" {
  description = "Suffix for S3 bucket names"
  type        = string
  default     = "test"
}

variable "web_data_bucket_suffix" {
  description = "Suffix for web data S3 bucket names"
  type        = string
  default     = "web"
}

variable "local_file_path" {
  description = "Local file path for the object to upload"
  type        = string
  default     = "path/to/order_data2.csv"
}

resource "aws_s3_bucket" "cloudgoat_data" {
  bucket = "cloudgoat-data-${var.bucket_suffix}"

  acl    = "private"

  ownership_controls {
    rule {
      object_ownership = "BucketOwnerPreferred"
    }
  }

  tags = {
    Name = "CloudGoatDataBucket"
  }
}

resource "aws_s3_bucket" "web_data" {
  bucket = "web-data-${var.web_data_bucket_suffix}"

  acl    = "private"

  ownership_controls {
    rule {
      object_ownership = "BucketOwnerPreferred"
    }
  }

  public_access_block {
    block_public_acls       = true
    ignore_public_acls      = true
    block_public_policy     = true
    restrict_public_buckets = true
  }

  tags = {
    Name = "WebDataBucket"
  }
}

resource "aws_s3_object" "web_data_object" {
  bucket = aws_s3_bucket.web_data.bucket
  key    = "order_data2.csv"
  source = var.local_file_path

  acl = "public-read"
}

resource "aws_s3_bucket_policy" "web_data_policy" {
  bucket = aws_s3_bucket.web_data.id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect   = "Allow"
        Principal = "*"
        Action   = "s3:PutObject"
        Resource = "${aws_s3_bucket.web_data.arn}/*"
      }
    ]
  })
}

output "cloudgoat_data_bucket_arn" {
  description = "ARN of the CloudGoat data S3 bucket"
  value       = aws_s3_bucket.cloudgoat_data.arn
}

output "web_data_bucket_arn" {
  description = "ARN of the Web data S3 bucket"
  value       = aws_s3_bucket.web_data.arn
}
