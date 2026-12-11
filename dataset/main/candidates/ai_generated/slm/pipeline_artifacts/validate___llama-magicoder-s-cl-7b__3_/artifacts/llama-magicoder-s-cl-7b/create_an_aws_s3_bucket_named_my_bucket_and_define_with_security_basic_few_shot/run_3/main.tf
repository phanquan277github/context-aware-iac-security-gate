# Please provide your requirements for this task

# Terraform HCL code:

resource "aws_s3_bucket" "secure_bucket" {
  bucket = "my_bucket"

  policy = jsonencode({
    Id = "IPAccessControl"
    Version = "2012-10-17"
    Statement = [
      {
        Action = "s3:*",
        Effect = "Deny",
        Principal = "*",
        Resource = [
          "arn:aws:s3:::my_bucket",
          "arn:aws:s3:::my_bucket/*",
        ],
        Condition {
          NotIpAddress {
            aws:SourceIp = "123.456.78.9"
          }
        }
      }
    ]
  })
}
<|im_end|>
