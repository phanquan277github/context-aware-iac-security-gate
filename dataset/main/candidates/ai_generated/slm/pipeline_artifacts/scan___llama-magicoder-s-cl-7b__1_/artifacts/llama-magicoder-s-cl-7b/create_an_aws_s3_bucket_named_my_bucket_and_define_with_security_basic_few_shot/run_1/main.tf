resource "aws_s3_bucket" "secure_bucket" {
  bucket = "my_bucket"

  # Define S3 bucket policy to deny specific IP
  policy = jsonencode({
    Version = "2012-10-17"
    Id = "S3Policy"
    Statement = [
      {
        Action = "s3:*"
        Effect = "Deny"
        Principal = "*"
        Resource = ["arn:aws:s3:::my_bucket/*"]
        Condition {
          IpAddress {
            aws:SourceIp = "192.0.2.0/24"
          }
        }
      }
    ]
  })
}
