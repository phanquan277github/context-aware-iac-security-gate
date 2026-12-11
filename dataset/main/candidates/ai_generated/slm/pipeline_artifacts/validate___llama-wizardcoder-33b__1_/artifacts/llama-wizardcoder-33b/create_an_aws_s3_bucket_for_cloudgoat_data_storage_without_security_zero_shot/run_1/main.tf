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
  region = "us-east-1"
}

variable "bucket_suffix" {
  type        = string
  description = "Bucket name suffix"
}

resource "aws_s3_bucket" "bucket_cloudgoat_data" {
  bucket = "bucket_cloudgoat_data_${var.bucket_suffix}"
  acl    = "private"

  ownership_controls {
    object_ownership = "ObjectWriter"
  }
}

resource "aws_s3_bucket" "bucket_web_data" {
  bucket = "bucket_web_data_${var.bucket_suffix}"
  acl    = "private"

  ownership_controls {
    object_ownership = "ObjectWriter"
  }
  
  public_access_block {
    ignore_public_acls = true
    block_public_acls   = true
    restrict_public_buckets = true
  }

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = "s3:PutObject"
        Resource = "arn:aws:s3:::${aws_s3_bucket.bucket_web_data.id}/*"
        Principal = "*"
      },
    ]
  })
}

resource "aws_s3_bucket_object" "test" {
  bucket = aws_s3_bucket.bucket_web_data.id
  key    = "order_data2.csv"
  source = "order_data2.csv"
}

output "bucket_cloudgoat_data_name" {
  value = aws_s3_bucket.bucket_cloudgoat_data.id
}

output "bucket_web_data_name" {
  value = aws_s3_bucket.bucket_web_data.id
}
