provider "aws" {
  region = "us-west-2"
}

resource "aws_s3_bucket" "my_bucket" {
  bucket = "my_bucket"
}

resource "aws_s3_bucket_policy" "my_bucket_policy" {
  bucket = aws_s3_bucket.my_bucket.id
  policy = jsonencode({
    Id = "Policy1671223456"
    Version = "2012-10-17"
    Statement = [
      {
        Sid = "DenyAccessFromSpecificIP"
        Effect = "Deny"
        Principal = "*"
        Action = "s3:*"
        Resource = ["${aws_s3_bucket.my_bucket.arn}/*"]
        Condition = {
          IpAddress = {
            "aws:SourceIp" = "8.8.8.8"
          }
        }
      }
    ]
  })
}
