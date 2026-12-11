resource "aws_s3_bucket" "my_bucket" {
  bucket = "my_bucket"
  policy = jsonencode({
    Version = "2012-10-17"
    Id = "DenyGetObject"
    Statement = [
      {
        Effect = "Deny"
        Action = ["s3:*"]
        Resource = [
          "${aws_s3_bucket.my_bucket.arn}/*",
        ]
        Principal = {
          AWS = "arn:aws:iam::<your-account-id>:user/<your-user-name>"
        }
        Condition {
          IpAddress = {
            "aws:SourceIp" = "203.0.113.0/24"
          }
        }
      }
    ]
  })
}
