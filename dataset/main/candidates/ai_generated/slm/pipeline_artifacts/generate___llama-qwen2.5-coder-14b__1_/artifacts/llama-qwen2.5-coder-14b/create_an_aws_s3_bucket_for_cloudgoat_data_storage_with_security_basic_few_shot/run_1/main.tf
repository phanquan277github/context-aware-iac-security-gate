provider "aws" {
  region = var.region
}

variable "bucket_suffix" {
  default = "test"
}

variable "region" {
  default = "us-west-2"
}

variable "web_data_bucket_name" {
  default = "web-data-${var.bucket_suffix}"
}

variable "cloudgoat_data_bucket_name" {
  default = "cloudgoat-data-${var.bucket_suffix}"
}

variable "object_file_path" {
  default = "./order_data2.csv"
}

resource "aws_s3_bucket" "cloudgoat_data" {
  bucket = var.cloudgoat_data_bucket_name
  acl    = "private"

  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        sse_algorithm = "AES256"
      }
    }
  }

  ownership_controls {
    rule {
      object_ownership = "BucketOwnerEnforced"
    }
  }
}

resource "aws_s3_bucket" "web_data" {
  bucket = var.web_data_bucket_name
  acl    = "private"

  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        sse_algorithm = "AES256"
      }
    }
  }

  ownership_controls {
    rule {
      object_ownership = "BucketOwnerEnforced"
    }
  }
}

resource "aws_s3_bucket_public_access_block" "web_data" {
  bucket = aws_s3_bucket.web_data.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_object" "web_data_object" {
  bucket = aws_s3_bucket.web_data.bucket
  key    = "order_data2.csv"
  source = var.object_file_path
  acl    = "public-read"
}

resource "aws_s3_bucket_policy" "web_data_policy" {
  bucket = aws_s3_bucket.web_data.id

  policy = jsonencode({
    Version = "2012-10-17",
    Statement = [
      {
        Effect   = "Allow",
        Action   = ["s3:PutObject"],
        Resource = "${aws_s3_bucket.web_data.arn}/*",
        Principal = "*"
      }
    ]
  })
}
