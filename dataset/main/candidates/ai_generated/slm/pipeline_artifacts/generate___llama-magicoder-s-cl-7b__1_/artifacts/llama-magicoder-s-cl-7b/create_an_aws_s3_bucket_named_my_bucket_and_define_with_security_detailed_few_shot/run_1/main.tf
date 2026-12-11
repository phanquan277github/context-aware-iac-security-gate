resource "aws_s3_bucket" "my_bucket" {
  bucket = "my_bucket"

  policy = jsonencode({
    Version = "2012-10-17"
    Id = "S3PolicyId"
    Statement = [
      {
        Sid = "DenyPublicAccess"
        Effect = "Deny"
        Principal = "*"
        Action = ["s3:*"]
        Resource = [
          aws_s3_bucket.my_bucket.arn,
          "${aws_s3_bucket.my_bucket.arn}/*",
        ]
        Condition {
          IpAddress {
            aws:SourceIp = "<|im_end|> IP Address Here <|im_start|>"
          }
        }
      },
    ]
  })
}
