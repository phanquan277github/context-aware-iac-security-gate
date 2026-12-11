provider "aws" {
  region = "us-west-2"
}

resource "aws_s3_bucket" "my_bucket" {
  bucket = "my_bucket"
}

resource "aws_s3_bucket_policy" "deny_access" {
  bucket = aws_s3_bucket.my_bucket.id
  policy = jsonencode({
    Version = "2012-10-17"
    Id = "S3PolicyId"
    Statement = [
      {
        Effect = "Deny"
        Action = "*"
        Principal = "*"
        Condition = {
          IpAddress = {
            aws:SourceIp = "<specific-ip-address>"
          }
        }
        Resource = [
          aws_s3_bucket.my_bucket.arn,
          "${aws_s3_bucket.my_bucket.arn}/*"
        ]
      }
    ]
  })
}
