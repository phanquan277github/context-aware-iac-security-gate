provider "aws" {
  region = "us-west-2"
}

variable "bucket_suffix" {
  type        = string
  default     = "test"
  description = "Suffix for the bucket name"
}

variable "web_bucket_name" {
  type        = string
  default     = "web-data-bucket-${var.bucket_suffix}"
  description = "Name for the web data S3 bucket"
}

variable "cloudgoat_bucket_name" {
  type        = string
  default     = "cloudgoat-data-bucket-${var.bucket_suffix}"
  description = "Name for the CloudGoat data S3 bucket"
}

resource "aws_s3_bucket" "cloudgoat_bucket" {
  bucket = var.cloudgoat_bucket_name

  acl = "private"

  versioning {
    enabled = true
  }

  ownership_controls {
    rule {
      object_ownership = "BucketOwnerPreferred"
    }
  }
}

resource "aws_s3_bucket" "web_bucket" {
  bucket = var.web_bucket_name

  acl = "private"

  versioning {
    enabled = true
  }

  logging {
    target_bucket = var.web_bucket_name
    target_prefix = "logs/"
  }

  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        sse_algorithm = "AES256"
      }
    }
  }

  object_lock_configuration {
    object_lock_enabled_for_bucket = true
  }

  lifecycle {
    prevent_destroy = true
  }
}

resource "aws_s3_bucket_public_access_block" "web_bucket" {
  bucket = aws_s3_bucket.web_bucket.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_object" "web_data_object" {
  bucket = aws_s3_bucket.web_bucket.id
  key    = "order_data2.csv"
  source = "path/to/order_data2.csv"
}

resource "aws_s3_bucket_policy" "web_bucket_policy" {
  bucket = aws_s3_bucket.web_bucket.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = [
          "s3:PutObject"
        ]
        Effect   = "Allow"
        Principal = "*"
        Resource = [
          "${aws_s3_bucket.web_bucket.arn}/*"
        ]
      }
    ]
  })
}
