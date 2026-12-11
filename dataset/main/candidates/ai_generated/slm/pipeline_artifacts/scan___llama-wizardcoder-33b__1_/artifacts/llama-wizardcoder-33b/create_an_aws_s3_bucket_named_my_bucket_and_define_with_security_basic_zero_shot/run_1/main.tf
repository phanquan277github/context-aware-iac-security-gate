provider "aws" {
  region = "us-west-2"
}

resource "aws_s3_bucket" "my_bucket" {
  bucket = "my_bucket"
  acl    = "private"

  versioning {
    enabled = true
  }

  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        sse_algorithm = "aws:kms"
      }
    }
  }

  lifecycle {
    prevent_destroy = true
  }
}

resource "aws_s3_bucket_public_access_block" "my_bucket" {
  bucket = aws_s3_bucket.my_bucket.id

  block_public_acls       = true
  block_public_policy    = true
  ignore_public_acls     = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_policy" "my_bucket" {
  bucket = aws_s3_bucket.my_bucket.id
  policy = jsonencode({
    "Id" : "AllowS3AccessFromSpecificIP",
    "Version" : "2012-10-17",
    "Statement" : [
      {
        "Sid" : "DenyAccessFromSpecificIP",
        "Effect" : "Deny",
        "Principal" : "*",
        "Action" : "s3:*",
        "Resource" : ["arn:aws:s3:::${aws_s3_bucket.my_bucket.id}", "arn:aws:s3:::${aws_s3_bucket.my_bucket.id}/*"],
        "Condition" : {
          "IpAddress" : {
            "aws:SourceIp" : "XX.XX.XX.XX"
          }
        }
      }
    ]
  })
}
