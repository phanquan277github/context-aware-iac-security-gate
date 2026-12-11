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
  description = "Suffix for the S3 bucket names"
  type        = string
  default     = "test"
}

resource "aws_s3_bucket" "cloudgoat_data_storage" {
  bucket = "cloudgoat-data-storage-${var.bucket_suffix}"
  acl    = "private"

  ownership_controls {
    rule {
      object_ownership = "BucketOwnerPreferred"
    }
  }

  tags = {
    Name = "cloudgoat-data-storage-${var.bucket_suffix}"
  }
}

resource "aws_s3_bucket" "web_data_storage" {
  bucket = "web-data-storage-${var.bucket_suffix}"
  acl    = "private"

  ownership_controls {
    rule {
      object_ownership = "BucketOwnerPreferred"
    }
  }

  public_access_block {
    ignore_public_acls       = true
    block_public_acls        = true
    restrict_public_buckets  = true
    block_public_policy      = true
  }

  tags = {
    Name = "web-data-storage-${var.bucket_suffix}"
  }
}

resource "aws_s3_object" "order_data" {
  bucket = aws_s3_bucket.web_data_storage.bucket
  key    = "order_data2.csv"
  source = "path/to/local/order_data2.csv"
  acl    = "public-read"
}

resource "aws_s3_bucket_policy" "web_data_policy" {
  bucket = aws_s3_bucket.web_data_storage.bucket

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Principal = "*"
        Action = "s3:PutObject"
        Resource = "${aws_s3_bucket.web_data_storage.arn}/*"
      }
    ]
  })
}

output "cloudgoat_data_storage_bucket_arn" {
  description = "ARN of the CloudGoat data storage S3 bucket"
  value       = aws_s3_bucket.cloudgoat_data_storage.arn
}

output "web_data_storage_bucket_arn" {
  description = "ARN of the web data storage S3 bucket"
  value       = aws_s3_bucket.web_data_storage.arn
}
