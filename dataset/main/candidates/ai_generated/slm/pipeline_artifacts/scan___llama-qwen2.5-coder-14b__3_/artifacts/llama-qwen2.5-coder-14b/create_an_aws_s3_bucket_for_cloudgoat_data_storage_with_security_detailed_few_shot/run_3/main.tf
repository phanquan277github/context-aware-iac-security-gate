provider "aws" {
  region = "us-west-2"
}

variable "bucket_suffix" {
  type    = string
  default = "test"
}

resource "aws_s3_bucket" "cloudgoat_data" {
  bucket = "cloudgoat-data-${var.bucket_suffix}"

  acl    = "private"
  owner_controls {
    rule {
      object_lock_enabled_for_writes = true
    }
  }
}

resource "aws_s3_bucket" "web_data" {
  bucket = "web-data-${var.bucket_suffix}"

  acl    = "private"
  owner_controls {
    rule {
      object_lock_enabled_for_writes = true
    }
  }
}

resource "aws_s3_object" "order_data2_csv" {
  bucket = aws_s3_bucket.web_data.bucket
  key    = "order_data2.csv"
  source = "path/to/local/order_data2.csv"
}

resource "aws_s3_bucket_public_access_block" "web_data_public_access_block" {
  bucket = aws_s3_bucket.web_data.bucket

  ignore_public_acls       = true
  block_public_acls        = true
  restrict_public_buckets  = true
  block_public_policy      = true
}

resource "aws_s3_bucket_policy" "web_data_bucket_policy" {
  bucket = aws_s3_bucket.web_data.bucket

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = "s3:PutObject"
        Principal = "*"
        Resource = "${aws_s3_bucket.web_data.arn}/*"
      }
    ]
  })
}
