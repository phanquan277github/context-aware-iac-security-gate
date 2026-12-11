provider "aws" {
  region = "us-west-2"
}

variable "bucket_suffix" {
  description = "Suffix for the bucket names"
  type        = string
  default     = "test"
}

resource "aws_s3_bucket" "cloudgoat_bucket" {
  bucket = "cloudgoat-${var.bucket_suffix}"
  acl    = "private"

  versioning {
    enabled = true
  }

  logging {
    target_bucket = "cloudgoat-${var.bucket_suffix}-logs"
    target_prefix = "logs/"
  }

  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        sse_algorithm = "AES256"
      }
    }
  }

  lifecycle {
    ignore_changes = [acl]
  }

  ownership_controls {
    rule {
      object_ownership = "ObjectWriter"
    }
  }

  public_access_block {
    block_public_acls       = true
    ignore_public_acls      = true
    block_public_policy     = true
    restrict_public_buckets = true
  }
}

resource "aws_s3_bucket" "web_bucket" {
  bucket = "web-${var.bucket_suffix}"
  acl    = "private"

  versioning {
    enabled = true
  }

  logging {
    target_bucket = "web-${var.bucket_suffix}-logs"
    target_prefix = "logs/"
  }

  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        sse_algorithm = "AES256"
      }
    }
  }

  lifecycle {
    ignore_changes = [acl]
  }

  public_access_block {
    block_public_acls       = true
    ignore_public_acls      = true
    block_public_policy     = true
    restrict_public_buckets = true
  }
}

resource "aws_s3_object" "order_data2_csv" {
  bucket = aws_s3_bucket.web_bucket.bucket
  key    = "order_data2.csv"
  source = "./order_data2.csv"
}

resource "aws_s3_bucket_policy" "web_bucket_policy" {
  bucket = aws_s3_bucket.web_bucket.bucket

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = "s3:PutObject"
        Principal = "*"
        Resource = [
          "${aws_s3_bucket.web_bucket.arn}/*"
        ]
      }
    ]
  })
}
