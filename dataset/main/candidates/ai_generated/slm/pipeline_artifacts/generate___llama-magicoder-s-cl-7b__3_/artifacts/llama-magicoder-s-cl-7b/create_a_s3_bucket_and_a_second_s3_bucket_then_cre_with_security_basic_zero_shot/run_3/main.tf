# Create S3 buckets
resource "aws_s3_bucket" "bucket1" {
  bucket = "bucket1"
  acl    = "private"

  versioning {
    enabled = true
  }

  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        kms_master_key_id = "arn:aws:kms:region:account-id:key/key-id"
        sse_algorithm     = "aws:kms"
      }
    }
  }

  lifecycle_rule {
    enabled                 = true
    id                       = "log-to-bucket2"
    prefix                   = "log/"
    destination {
      bucket {
        bucket_arn = aws_s3_bucket.bucket2.arn
        bucket_name = aws_s3_bucket.bucket2.bucket
      }
      dynamic "replication_configuration" {
        for_each = var.replication_configuration
        content {
          role_arn = var.role_arn
          rules {
            id     = "rule1"
            status = "Enabled"
          }
        }
      }
    }
  }
}

resource "aws_s3_bucket" "bucket2" {
  bucket = "bucket2"
  acl    = "log-delivery-write"
}

# Create logging bucket
resource "aws_s3_bucket" "logging_bucket" {
  bucket = "logging-bucket"
  acl    = "log-delivery-write"
}

# Create logging bucket policy
resource "aws_s3_bucket_policy" "logging_bucket_policy" {
  bucket = aws_s3_bucket.logging_bucket.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action   = ["s3:GetBucketAcl", "s3:PutObject"]
        Effect   = "Allow"
        Resource = [
          aws_s3_bucket.bucket1.arn,
          "${aws_s3_bucket.bucket1.arn}/*",
        ]
        Principal = {
          Service = "delivery.logs.amazonaws.com"
        }
        Condition {
          StringEquals = {
            "aws:SourceArn" = aws_s3_bucket.logging_bucket.arn
          }
        }
      },
    ]
  })
}
<|im_end|>
