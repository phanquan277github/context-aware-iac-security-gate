resource "aws_s3_bucket" "my_bucket" {
  # ...

  # Deny access from a specific IP address
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Sid = "DenyAccess"
      Effect = "Deny"
      Principal = "*"
      Action = "s3:*"
      Resource = "arn:aws:s3:::my_bucket/*"
      Condition = {
        NotIpAddress = {
          "aws:SourceIp" = "1.2.3.4/32"
        }
      }
    }]
  })
}
