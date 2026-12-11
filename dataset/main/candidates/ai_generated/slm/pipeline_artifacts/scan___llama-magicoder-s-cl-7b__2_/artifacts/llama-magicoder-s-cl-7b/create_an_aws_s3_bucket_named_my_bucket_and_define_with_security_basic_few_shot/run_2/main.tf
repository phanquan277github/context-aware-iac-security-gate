# Generated code

resource "aws_s3_bucket" "my_bucket" {
  bucket = "my_bucket"

  # Use a versioned policy to block specific IP
  policy = jsonencode({
    Version = "2012-10-17"
    Id = "S3Policy"
    Statement = [
      {
        Action = "*"
        Effect = "Deny"
        Principal = {
          AWS = "specific-ip-address/32"
        }
        Resource = aws_s3_bucket.my_bucket.arn
        Sid = "SpecificIpBlock"
      }
    ]
  })
}

resource "aws_s3_bucket_versioning" "my_bucket" {
  bucket = aws_s3_bucket.my_bucket.id
  versioning_configuration {
    status = "Enabled"
  }
}
<|im_end|>
