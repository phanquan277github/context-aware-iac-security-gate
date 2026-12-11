Generating infrastructure code...

provider "aws" {
  region = "eu-west-1"
}

variable "bucket_suffix" {
  type        = string
  description = "Bucket suffix"
  default     = "test"
}

resource "aws_s3_bucket" "data" {
  bucket = "cloudgoat-data-${var.bucket_suffix}"
  acl    = "private"

  owner_id = "ObjectWriter"

  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        sse_algorithm     = "AES256"
        kms_master_key_id = "alias/aws/s3"
      }
    }
  }
}

resource "aws_s3_bucket" "web" {
  bucket = "cloudgoat-web-${var.bucket_suffix}"
  acl    = "private"

  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        sse_algorithm     = "AES256"
        kms_master_key_id = "alias/aws/s3"
      }
    }
  }

  public_access_block {
    block_public_acls       = true
    block_public_policy     = true
    ignore_public_acls      = true
    restrict_public_buckets = true
  }
}

resource "aws_s3_bucket_object" "order_data" {
  bucket = aws_s3_bucket.web.id
  key    = "order_data2.csv"
  source = "/path/to/local/file"
}

resource "aws_s3_bucket_policy" "web_data" {
  bucket = aws_s3_bucket.web.id

  policy = jsonencode({
    Version = "2012-10-17"
    Id      = "PutObjectPolicy"
    Statement = [
      {
        Sid    = "AllowPutObject"
        Effect = "Allow"
        Principal = {
          "*" = []
        }
        Action   = "s3:PutObject"
        Resource = "arn:aws:s3:::${aws_s3_bucket.web.id}/*"
      }
    ]
  })
}
<|im_end|>
