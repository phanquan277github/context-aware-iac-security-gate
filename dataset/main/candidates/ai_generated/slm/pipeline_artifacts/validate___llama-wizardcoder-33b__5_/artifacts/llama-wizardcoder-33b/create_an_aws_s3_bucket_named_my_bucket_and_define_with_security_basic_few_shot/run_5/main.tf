provider "aws" {
  region = "us-west-2"
}

resource "aws_s3_bucket" "my_bucket" {
  bucket = "my_bucket"
}

resource "aws_s3_bucket_policy" "my_bucket_policy" {
  bucket = aws_s3_bucket.my_bucket.id

  policy = jsonencode({
    Id = "MyPolicy"
    Version = "2012-10-17"
    Statement = [
      {
        Sid = "DenyFromSpecificIP"
        Effect = "Deny"
        Principal = "*"
        Action = "s3:*"
        Resource = ["${aws_s3_bucket.my_bucket.arn}/*"]
        Condition = {
          IpAddress = {
            "aws:SourceIp" = "192.0.2.0"
          }
        }
      }
    ]
  })
}
