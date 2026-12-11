terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 4.0"
    }
  }
}

provider "aws" {
  region = "us-west-2"
}

variable "bucket_suffix" {
  description = "Suffix for S3 bucket names"
  default     = "test"
}

# CloudGoat data storage bucket
resource "aws_s3_bucket" "cloudgoat_data_bucket" {
  bucket = "cloudgoat-data-${var.bucket_suffix}"
  acl    = "private"

  versioning {
    enabled = true
  }

  logging {
    target_bucket = "cloudgoat-data-logs"
    target_prefix = "cloudgoat-data/"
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
    Name        = "CloudGoat Data Bucket"
    Environment = "test"
  }
}

# Web data storage bucket
resource "aws_s3_bucket" "web_data_bucket" {
  bucket = "web-data-${var.bucket_suffix}"
  acl    = "private"

  versioning {
    enabled = true
  }

  logging {
    target_bucket = "web-data-logs"
    target_prefix = "web-data/"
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

  tags = {
    Name        = "Web Data Bucket"
    Environment = "test"
  }
}

# Upload an object to the web data bucket
resource "aws_s3_object" "order_data" {
  bucket = aws_s3_bucket.web_data_bucket.bucket
  key    = "order_data2.csv"
  source = "local/path/to/order_data2.csv"
  acl    = "private"

  server_side_encryption = "AES256"
}

# Bucket policy for web data bucket
resource "aws_s3_bucket_policy" "web_data_bucket_policy" {
  bucket = aws_s3_bucket.web_data_bucket.bucket

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect   = "Allow"
        Action   = "s3:PutObject"
        Resource = "${aws_s3_bucket.web_data_bucket.arn}/*"
        Principal = "*"
      }
    ]
  })
}

resource "aws_s3_bucket" "cloudgoat_data_logs" {
  bucket = "cloudgoat-data-logs-${var.bucket_suffix}"
  acl    = "log-delivery-write"

  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        sse_algorithm = "AES256"
      }
    }
  }

  tags = {
    Name        = "CloudGoat Data Logs"
    Environment = "test"
  }
}

resource "aws_s3_bucket" "web_data_logs" {
  bucket = "web-data-logs-${var.bucket_suffix}"
  acl    = "log-delivery-write"

  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        sse_algorithm = "AES256"
      }
    }
  }

  tags = {
    Name        = "Web Data Logs"
    Environment = "test"
  }
}
