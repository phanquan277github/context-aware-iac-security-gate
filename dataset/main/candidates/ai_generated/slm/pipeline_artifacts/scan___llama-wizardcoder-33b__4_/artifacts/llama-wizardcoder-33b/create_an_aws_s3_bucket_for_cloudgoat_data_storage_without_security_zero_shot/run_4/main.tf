terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 5.0"
    }
  }

  required_version = ">= 1.5.0"
}

provider "aws" {
  region = "us-east-1"  # Set your desired region here
}

variable "bucket_suffix" {
  type    = string
  default = "test"
}

resource "aws_s3_bucket" "data_storage" {
  bucket = "data-storage-${var.bucket_suffix}"
  acl    = "private"

  ownership_controls {
    object_ownership = "ObjectWriter"
  }
}

resource "aws_s3_bucket" "web_data_storage" {
  bucket = "web-data-storage-${var.bucket_suffix}"
  acl    = "private"

  ownership_controls {
    object_ownership = "ObjectWriter"
  }

  public_access_block {
    ignore_public_acls = true
    block_public_acls  = true
    restrict_public_buckets = true
  }

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid = "AllowPublicRead"
        Effect = "Allow"
        Principal = "*"
        Action = ["s3:PutObject"]
        Resource = "arn:aws:s3:::${aws_s3_bucket.web_data_storage.id}/*"
      }
    ]
  })
}

resource "aws_s3_bucket_object" "order_data" {
  bucket = aws_s3_bucket.web_data_storage.id
  key    = "order_data2.csv"
  source = "local_path/order_data2.csv"  # Set your file path here
}

output "data_storage_bucket_name" {
  value = aws_s3_bucket.data_storage.id
}

output "web_data_storage_bucket_name" {
  value = aws_s3_bucket.web_data_storage.id
}

output "order_data_object_etag" {
  value = aws_s3_bucket_object.order_data.etag
}
