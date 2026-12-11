provider "aws" {
  region = "us-west-2"  # Ensure this is set to your desired AWS region
}

variable "bucket_suffix" {
  description = "Suffix for the bucket names"
  default     = "test"
}

# CloudGoat data storage bucket
resource "aws_s3_bucket" "cloudgoat_bucket" {
  bucket = "cloudgoat-${var.bucket_suffix}"
  acl    = "private"

  versioning {
    enabled = true
  }

  logging {
    target_bucket = aws_s3_bucket.logging_bucket.bucket
    target_prefix = "cloudgoat-logs/"
  }

  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        sse_algorithm = "AES256"
      }
    }
  }

  ownership_controls {
    rule {
      object_ownership = "ObjectWriter"
    }
  }

  tags = {
    Name        = "CloudGoatBucket-${var.bucket_suffix}"
    Environment = "test"
  }
}

# Logging bucket
resource "aws_s3_bucket" "logging_bucket" {
  bucket = "logging-${var.bucket_suffix}"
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

  tags = {
    Name        = "LoggingBucket-${var.bucket_suffix}"
    Environment = "test"
  }
}

# Web data storage bucket
resource "aws_s3_bucket" "web_bucket" {
  bucket = "web-${var.bucket_suffix}"
  acl    = "public-read"

  public_access_block {
    ignore_public_acls       = true
    block_public_acls        = true
    block_public_buckets     = true
    restrict_public_buckets  = true
  }

  versioning {
    enabled = true
  }

  logging {
    target_bucket = aws_s3_bucket.logging_bucket.bucket
    target_prefix = "web-logs/"
  }

  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        sse_algorithm = "AES256"
      }
    }
  }

  tags = {
    Name        = "WebBucket-${var.bucket_suffix}"
    Environment = "test"
  }
}

# Bucket policy for web data bucket
resource "aws_s3_bucket_policy" "web_bucket_policy" {
  bucket = aws_s3_bucket.web_bucket.bucket

  policy = jsonencode({
    Version = "2012-10-17",
    Statement = [
      {
        Action = "s3:PutObject",
        Effect = "Allow",
        Principal = "*",
        Resource = [
          "${aws_s3_bucket.web_bucket.arn}/*"
        ]
      }
    ]
  })
}

# Upload an object to the web data bucket
resource "aws_s3_object" "order_data2_csv" {
  bucket = aws_s3_bucket.web_bucket.bucket
  key    = "order_data2.csv"
  source = "path/to/order_data2.csv"  # Update with the actual file path

  acl = "public-read"

  server_side_encryption = "AES256"

  tags = {
    Name = "OrderData2"
  }
}
