provider "aws" {
  region = "us-west-2"
}

resource "aws_s3_bucket" "my_bucket" {
  bucket = "my_bucket"
}

resource "aws_s3_bucket_policy" "my_bucket_policy" {
  bucket = aws_s3_bucket.my_bucket.bucket

  policy = jsonencode({
    Version = "2012-10-17",
    Id      = "DenyAccessFromSpecificIP",
    Statement = [
      {
        Effect   = "Deny",
        Action   = "s3:*",
        Resource = [
          "arn:aws:s3:::${aws_s3_bucket.my_bucket.bucket}",
          "arn:aws:s3:::${aws_s3_bucket.my_bucket.bucket}/*"
        ],
        Principal = "*",
        Condition = {
          IpAddress = {
            "aws:SourceIp" = "192.0.2.0/32"
          }
        }
      }
    ]
  })
}
