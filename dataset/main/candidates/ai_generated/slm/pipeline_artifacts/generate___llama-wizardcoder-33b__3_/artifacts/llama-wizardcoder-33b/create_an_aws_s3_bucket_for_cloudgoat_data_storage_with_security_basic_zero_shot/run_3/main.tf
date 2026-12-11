provider "aws" {
  region = "us-west-2"
}

variable "bucket_suffix" {
  type    = string
  default = "test"
}

resource "aws_s3_bucket" "cloudgoat_data_bucket" {
  bucket = "cloudgoat-data-${var.bucket_suffix}"

  acl = "private"

  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        sse_algorithm = "AES256"
      }
    }
  }

  versioning {
    enabled = true
  }

  lifecycle {
    prevent_destroy = false
  }
}

resource "aws_s3_bucket" "web_data_bucket" {
  bucket = "web-data-${var.bucket_suffix}"

  acl = "private"

  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        sse_algorithm = "AES256"
      }
    }
  }

  versioning {
    enabled = true
  }

  public_access_block {
    ignore_public_acls = true
    block_public_acls   = true
    restrict_public_buckets = true
  }

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid = "AllowPutObject"
        Effect = "Allow"
        Principal = "*"
        Action = "s3:PutObject"
        Resource = "arn:aws:s3:::${aws_s3_bucket.web_data_bucket.id}/*"
      },
    ]
  })

  lifecycle {
    prevent_destroy = false
  }
}

resource "aws_s3_bucket_object" "order_data" {
  bucket = aws_s3_bucket.web_data_bucket.id
  key    = "order_data2.csv"
  source = "path/to/local/file.csv"
}
