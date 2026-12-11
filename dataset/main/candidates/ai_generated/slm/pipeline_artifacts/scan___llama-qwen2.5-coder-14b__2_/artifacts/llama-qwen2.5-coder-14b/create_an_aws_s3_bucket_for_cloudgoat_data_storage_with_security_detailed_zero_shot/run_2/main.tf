provider "aws" {
  region = "us-west-2"
}

variable "bucket_suffix" {
  description = "Suffix to append to the bucket name"
  default     = "test"
}

# S3 bucket for CloudGoat data storage
resource "aws_s3_bucket" "cloudgoat_data" {
  bucket = "cloudgoat-data-${var.bucket_suffix}"
  acl    = "private"

  ownership_controls {
    rule {
      object_ownership = "BucketOwnerEnforced"
    }
  }
}

# S3 bucket for web data storage
resource "aws_s3_bucket" "web_data" {
  bucket = "web-data-${var.bucket_suffix}"
  acl    = "private"

  ownership_controls {
    rule {
      object_ownership = "BucketOwnerEnforced"
    }
  }

  public_access_block {
    block_public_acls       = true
    ignore_public_acls      = true
    block_public_policy     = true
    restrict_public_buckets = true
  }
}

# Upload an object to the web data bucket
resource "aws_s3_object" "order_data2" {
  bucket = aws_s3_bucket.web_data.bucket
  key    = "order_data2.csv"
  source = "./path/to/order_data2.csv"
  acl    = "private"
}

# Bucket policy for the web data bucket
resource "aws_s3_bucket_policy" "web_data_policy" {
  bucket = aws_s3_bucket.web_data.bucket

  policy = jsonencode({
    Version = "2012-10-17",
    Statement = [
      {
        Effect = "Allow",
        Action = "s3:PutObject",
        Principal = "*",
        Resource = "${aws_s3_bucket.web_data.arn}/*"
      }
    ]
  })
}
