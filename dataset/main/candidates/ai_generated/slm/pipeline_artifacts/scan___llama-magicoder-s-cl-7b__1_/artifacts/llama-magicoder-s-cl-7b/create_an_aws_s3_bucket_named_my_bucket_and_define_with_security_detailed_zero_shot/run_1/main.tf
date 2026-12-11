provider "aws" {
  region = "us-east-1"
}

resource "aws_s3_bucket" "my_bucket" {
  bucket = "my_bucket"

  policy = jsonencode({
    Version = "2012-10-17"
    Id = "S3PolicyId"
    Statement = [
      {
        Action = "s3:*"
        Effect = "Deny"
        Principal = {
          AWS = "1.2.3.4/32"
        }
        Resource = [
          aws_s3_bucket.my_bucket.arn,
          "${aws_s3_bucket.my_bucket.arn}/*"
        ]
      },
    ]
  })
}
