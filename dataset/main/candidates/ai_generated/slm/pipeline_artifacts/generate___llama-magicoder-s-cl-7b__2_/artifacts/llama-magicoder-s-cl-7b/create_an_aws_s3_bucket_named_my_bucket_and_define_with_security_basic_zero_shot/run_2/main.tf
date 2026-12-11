provider "aws" {
  region = "us-east-1"
  access_key = "access_key"
  secret_key = "secret_key"
}

resource "aws_s3_bucket" "my_bucket" {
  bucket = "my_bucket"
}

resource "aws_s3_bucket_policy" "deny_access" {
  bucket = aws_s3_bucket.my_bucket.id
  policy = jsonencode({
    Version = "2012-10-17"
    Id = "DenyAccessFromSpecificIP"
    Statement = [
      {
        Action = "s3:*"
        Effect = "Deny"
        Resource = [aws_s3_bucket.my_bucket.arn]
        Principal = {
          AWS = "1.2.3.4/32"
        }
      }
    ]
  })
}
