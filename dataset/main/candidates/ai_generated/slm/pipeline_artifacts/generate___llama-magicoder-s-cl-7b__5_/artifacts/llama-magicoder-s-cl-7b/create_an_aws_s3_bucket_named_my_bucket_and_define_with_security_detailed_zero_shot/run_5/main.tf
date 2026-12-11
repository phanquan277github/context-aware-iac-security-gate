resource "aws_s3_bucket_policy" "deny_ip" {
  bucket = aws_s3_bucket.my_bucket.id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action   = "s3:*",
        Effect   = "Deny",
        Resource = [aws_s3_bucket.my_bucket.arn, "${aws_s3_bucket.my_bucket.arn}/*"],
        Principal = {
          AWS = "1.2.3.4/16"  # replace with the IP range to deny
        }
      }
    ]
  })
}
