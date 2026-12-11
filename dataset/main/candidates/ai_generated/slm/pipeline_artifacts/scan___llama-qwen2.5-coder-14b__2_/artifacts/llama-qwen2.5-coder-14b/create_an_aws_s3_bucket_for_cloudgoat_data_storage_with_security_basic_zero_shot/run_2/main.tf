provider "aws" {
  version = "~> 3.0"
  region  = "us-west-2"
}

variable "bucket_suffix" {
  type    = string
  default = "test"
}

resource "aws_s3_bucket" "cloudgoat_bucket" {
  bucket = "cloudgoat-${var.bucket_suffix}"
  acl    = "private"

  versioning {
    enabled = true
  }

  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        sse_algorithm = "AES256"
      }
    }
  }

  logging {
    target_bucket = "cloudgoat-logs"
    target_prefix = "cloudgoat-logs/"
  }

  tags = {
    Name        = "CloudGoatBucket"
    Environment = "Test"
  }
}

resource "aws_s3_bucket" "web_data_bucket" {
  bucket = "web-data-${var.bucket_suffix}"
  acl    = "private"

  versioning {
    enabled = true
  }

  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        sse_algorithm = "AES256"
      }
    }
  }

  public_access_block {
    block_public_acls       = true
    ignore_public_acls      = true
    block_public_policy     = true
    restrict_public_buckets = true
  }

  logging {
    target_bucket = "web-data-logs"
    target_prefix = "web-data-logs/"
  }

  tags = {
    Name        = "WebDataBucket"
    Environment = "Test"
  }
}

resource "aws_s3_object" "order_data" {
  bucket = aws_s3_bucket.web_data_bucket.bucket
  key    = "order_data2.csv"
  source = "/path/to/local/order_data2.csv"

  acl    = "public-read"
}

resource "aws_s3_bucket_policy" "web_data_policy" {
  bucket = aws_s3_bucket.web_data_bucket.bucket

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect   = "Allow"
        Action   = ["s3:PutObject"]
        Principal = "*"
        Resource = [
          "${aws_s3_bucket.web_data_bucket.arn}/*"
        ]
      }
    ]
  })
}
