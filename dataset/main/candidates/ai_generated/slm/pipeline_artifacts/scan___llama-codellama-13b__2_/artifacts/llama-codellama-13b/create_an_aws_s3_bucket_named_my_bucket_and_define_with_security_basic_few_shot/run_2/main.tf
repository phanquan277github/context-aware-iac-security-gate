resource "aws_s3_bucket" "my_bucket" {
  bucket = "my_bucket"
}

resource "aws_s3_bucket_policy" "deny_access" {
  bucket = aws_s3_bucket.my_bucket.id
  policy = jsonencode({
    Version   = "2012-10-17"
    Id        = "DenyIPAccess"
    Statement = [
      {
        Effect = "Deny"
        Action = "*"
        Principal = {
          AWS = "*"
        }
        Resource = "*"
        Condition = {
          NotIpAddress = {
            "aws:SourceIp" = ["10.10.10.10/32"]
          }
        }
      }
    ]
  })
}
