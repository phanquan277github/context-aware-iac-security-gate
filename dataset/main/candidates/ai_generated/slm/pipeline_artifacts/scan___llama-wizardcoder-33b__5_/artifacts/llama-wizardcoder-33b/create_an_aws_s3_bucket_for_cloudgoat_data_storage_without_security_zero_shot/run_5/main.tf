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

variable "bucket_suffix" {
  type    = string
  default = "test"
}

resource "aws_s3_bucket" "cloudgoat_data_storage" {
  bucket = "cloudgoat-data-storage-${var.bucket_suffix}"
  acl    = "private"

  ownership_controls {
    object_writer = "BUCKET_OWNER_PREFERRED"
  }
}

resource "aws_s3_bucket" "web_data_storage" {
  bucket = "web-data-storage-${var.bucket_suffix}"
  acl    = "private"

  ownership_controls {
    object_writer = "BUCKET_OWNER_PREFERRED"
  }

  public_access_block {
    ignore_public_acls = true
    block_public_acls  = true
    restrict_public_buckets = true
  }
}

resource "aws_s3_bucket_object" "order_data" {
  bucket = aws_s3_bucket.web_data_storage.id
  key    = "order_data2.csv"
  source = "/path/to/order_data2.csv"
}

resource "aws_s3_bucket_policy" "allow_put_object" {
  bucket = aws_s3_bucket.web_data_storage.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid = "AllowPutObject"
        Effect = "Allow"
        Principal = "*"
        Action = "s3:PutObject"
        Resource = "arn:aws:s3:::${aws_s3_bucket.web_data_storage.bucket}/*"
      },
    ]
  })
}
