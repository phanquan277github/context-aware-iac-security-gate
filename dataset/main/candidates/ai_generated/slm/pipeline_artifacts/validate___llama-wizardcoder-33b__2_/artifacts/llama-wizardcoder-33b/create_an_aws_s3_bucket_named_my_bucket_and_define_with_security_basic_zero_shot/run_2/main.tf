provider "aws" {
  region = "us-west-2"
}

resource "aws_s3_bucket" "my_bucket" {
  bucket = "my_bucket"

  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        kms_master_key_id = "alias/aws/s3"
        sse_algorithm     = "aws:kms"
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

resource "aws_s3_bucket_policy" "my_bucket" {
  bucket = aws_s3_bucket.my_bucket.id

  policy = jsonencode({
    Id    = "MyBucketPolicy"
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "DenySpecificIP"
        Effect = "Deny"
        Principal = "*"
        Action   = "s3:*"
        Resource = ["${aws_s3_bucket.my_bucket.arn}/*"]
        Condition = {
          IpAddress = {
            "aws:SourceIp" = "SPECIFIC_IP_ADDRESS"
          }
        }
      },
    ]
  })
}
