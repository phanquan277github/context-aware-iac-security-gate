provider "aws" {
  region = "us-west-2"
}

variable "bucket_suffix" {
  description = "Suffix to append to the bucket names"
  default     = "test"
}

# S3 bucket for CloudGoat data storage
resource "aws_s3_bucket" "cloudgoat_bucket" {
  bucket = "cloudgoat-${var.bucket_suffix}"
  acl    = "private"

  # Ownership controls for ObjectWriter access
  ownership_controls {
    rule {
      object_ownership = "ObjectWriter"
    }
  }

  # Versioning
  versioning {
    enabled = true
  }
}

# S3 bucket for web data storage
resource "aws_s3_bucket" "web_data_bucket" {
  bucket = "web-data-${var.bucket_suffix}"
  acl    = "private"

  # Public access block settings
  public_access_block {
    ignore_public_acls       = true
    block_public_acls        = true
    restrict_public_buckets  = true
    block_public_policy      = true
  }

  # Bucket policy allowing 's3:PutObject' action for all principals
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

  # Versioning
  versioning {
    enabled = true
  }
}

# Upload object to the web data bucket
resource "aws_s3_object" "order_data2_csv" {
  bucket = aws_s3_bucket.web_data_bucket.bucket
  key    = "order_data2.csv"
  source = "path/to/local/order_data2.csv"
  acl    = "private"
}
