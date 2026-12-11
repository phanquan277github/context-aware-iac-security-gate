provider "aws" {
  region = "us-west-2"  # Specify your desired AWS region
}

variable "bucket_suffix" {
  type    = string
  default = "test"
}

resource "aws_s3_bucket" "cloudgoat_bucket" {
  bucket = "cloudgoat-data-${var.bucket_suffix}"
  acl    = "private"
  force_destroy = true

  versioning {
    enabled = true
  }

  logging {
    target_bucket = "log-bucket-${var.bucket_suffix}"
    target_prefix = "cloudgoat-logs/"
  }

  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        sse_algorithm = "AES256"
      }
    }
  }

  lifecycle {
    ignore_changes = [force_destroy]
  }
}

resource "aws_s3_bucket" "web_bucket" {
  bucket = "web-data-${var.bucket_suffix}"
  acl    = "private"
  force_destroy = true

  versioning {
    enabled = true
  }

  logging {
    target_bucket = "log-bucket-${var.bucket_suffix}"
    target_prefix = "web-logs/"
  }

  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        sse_algorithm = "AES256"
      }
    }
  }

  lifecycle {
    ignore_changes = [force_destroy]
  }
}

resource "aws_s3_bucket_public_access_block" "web_bucket_public_access_block" {
  bucket = aws_s3_bucket.web_bucket.id

  ignore_public_acls       = true
  block_public_acls        = true
  restrict_public_buckets  = true
  block_public_policy      = true
}

resource "aws_s3_bucket_ownership_controls" "web_bucket_ownership_controls" {
  bucket = aws_s3_bucket.web_bucket.id

  rule {
    object_ownership = "ObjectWriter"
  }
}

resource "aws_s3_object" "order_data" {
  bucket = aws_s3_bucket.web_bucket.id
  key    = "order_data2.csv"
  source = "/path/to/local/order_data2.csv"  # Update this path with the actual file location
}

resource "aws_s3_bucket_policy" "web_bucket_policy" {
  bucket = aws_s3_bucket.web_bucket.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Principal = "*"
        Action = "s3:PutObject"
        Resource = "${aws_s3_bucket.web_bucket.arn}/*"
      }
    ]
  })
}
