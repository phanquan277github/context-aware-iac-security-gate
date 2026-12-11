provider "aws" {
  required_version = ">= 3.40.0"
}

variable "bucket_suffix" {
  description = "Suffix for the S3 bucket names"
  type        = string
  default     = "test"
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

  lifecycle {
    prevent_destroy = true
  }

  tags = {
    Name        = "CloudGoatBucket"
    Environment = var.bucket_suffix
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

  lifecycle {
    prevent_destroy = true
  }

  tags = {
    Name        = "WebDataBucket"
    Environment = var.bucket_suffix
  }
}

resource "aws_s3_bucket_object" "order_data2_csv" {
  bucket = aws_s3_bucket.web_data_bucket.id
  key    = "order_data2.csv"
  source = "path/to/order_data2.csv"

  acl = "public-read"

  server_side_encryption = "AES256"
}

resource "aws_s3_bucket_policy" "web_data_bucket_policy" {
  bucket = aws_s3_bucket.web_data_bucket.id
  policy = jsonencode({
    Version = "2012-10-17",
    Statement = [
      {
        Effect = "Allow",
        Action = "s3:PutObject",
        Principal = "*",
        Resource = "${aws_s3_bucket.web_data_bucket.arn}/*"
      }
    ]
  })
}
