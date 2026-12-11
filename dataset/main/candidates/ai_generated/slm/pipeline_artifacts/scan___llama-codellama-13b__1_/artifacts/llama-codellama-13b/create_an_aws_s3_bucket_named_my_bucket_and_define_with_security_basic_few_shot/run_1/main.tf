resource "aws_s3_bucket" "my_bucket" {
  bucket = "my_bucket"
}

resource "aws_s3_bucket_policy" "my_bucket" {
  bucket = aws_s3_bucket.my_bucket.id
  policy = jsonencode({
    Version = "2012-10-17"
    Id      = "S3_Policy_For_My_Bucket"
    Statement = [
      {
        Action = "s3:*"
        Effect = "Deny"
        Principal = {
          AWS = "arn:aws:iam::123456789012:user/Bob"
        }
        Resource = "${aws_s3_bucket.my_bucket.arn}/*"
      }
    ]
  })
}
