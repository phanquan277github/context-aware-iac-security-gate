provider "aws" {
  region = "us-west-2"
}

resource "aws_s3_bucket" "my_bucket" {
  bucket = "my_bucket"

  tags = {
    Name        = "My bucket"
    Environment = "Dev"
  }
}

resource "aws_s3_bucket_policy" "my_bucket_policy" {
  bucket = aws_s3_bucket.my_bucket.id

  policy = jsonencode({
    Version = "2012-10-17"
    Id      = "my_bucket_policy"
    Statement = [
      {
        Sid       = "DenyAccessFromIP"
        Effect    = "Deny"
        Principal = "*"
        Action    = "s3:*"
        Resource  = "arn:aws:s3:::my_bucket/*"
        Condition = {
          "NotIpAddress" = {
            "aws:SourceIp" = "1.2.3.4/32"  # specify the IP address here
          }
        }
      }
    ]
  })
}
