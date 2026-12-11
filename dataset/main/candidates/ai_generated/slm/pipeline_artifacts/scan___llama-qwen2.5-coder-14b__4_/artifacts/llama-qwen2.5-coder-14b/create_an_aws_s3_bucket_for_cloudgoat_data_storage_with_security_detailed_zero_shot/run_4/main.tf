provider "aws" {
  region = "us-west-2"
}

variable "bucket_suffix" {
  default = "test"
}

resource "aws_s3_bucket" "cloudgoat_bucket" {
  bucket = "cloudgoat-data-${var.bucket_suffix}"
  acl    = "private"

  ownership_controls {
    rule {
      object_ownership = "ObjectWriter"
    }
  }
}

resource "aws_s3_bucket" "web_data_bucket" {
  bucket = "web-data-${var.bucket_suffix}"
  acl    = "private"

  public_access_block {
    block_public_acls       = true
    ignore_public_acls      = true
    block_public_policy     = true
    restrict_public_buckets = true
  }

  versioning {
    enabled = true
  }
}

resource "aws_s3_object" "order_data" {
  bucket = aws_s3_bucket.web_data_bucket.bucket
  key    = "order_data2.csv"
  source = "path/to/order_data2.csv"
}

resource "aws_s3_bucket_policy" "web_data_bucket_policy" {
  bucket = aws_s3_bucket.web_data_bucket.bucket

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = "s3:PutObject"
        Principal = "*"
        Resource = "${aws_s3_bucket.web_data_bucket.arn}/*"
      }
    ]
  })
}
