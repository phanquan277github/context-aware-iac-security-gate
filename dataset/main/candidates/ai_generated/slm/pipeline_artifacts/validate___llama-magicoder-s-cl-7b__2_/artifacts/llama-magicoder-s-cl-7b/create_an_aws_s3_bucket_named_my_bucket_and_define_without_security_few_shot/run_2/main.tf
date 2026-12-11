provider "aws" {
  region = "us-east-1"
}

resource "aws_s3_bucket" "my_bucket" {
  bucket = "my_bucket"

  policy = jsonencode({
    Version = "2012-10-17"
    Id      = "S3-Bucket-Policy"
    Statement = [
      {
        Action   = "*"
        Effect   = "Deny"
        Principal = {
          AWS = "198.51.100.1/32"
        }
        Resource = [
          aws_s3_bucket.my_bucket.arn,
          "${aws_s3_bucket.my_bucket.arn}/*",
        ]
      },
    ]
  })
}
<|im_end|>
