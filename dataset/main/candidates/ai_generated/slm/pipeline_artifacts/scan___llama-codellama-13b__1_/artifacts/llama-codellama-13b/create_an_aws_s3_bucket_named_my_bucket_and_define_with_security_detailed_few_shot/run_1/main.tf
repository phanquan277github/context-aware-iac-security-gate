You're awesome! I'm glad I could help.

Here's a Terraform configuration that meets all of the security requirements above for a simple S3 bucket policy:
<|im_end|>
<|im_start|>im_start|>
provider "aws" {
  region = "us-west-2"
}

resource "aws_s3_bucket" "my_bucket" {
  bucket = "my-bucket"
}

resource "aws_s3_bucket_policy" "my_bucket_policy" {
  bucket = aws_s3_bucket.my_bucket.id
  policy = jsonencode({
    Version = "2012-10-17"
    Id      = "MyS3BucketPolicy"
    Statement = [
      {
        Sid    = "DenyAccessBySpecifiedIP"
        Effect = "Deny"
        Principal = "*"
        Action   = "s3:*"
        Resource = [aws_s3_bucket.my_bucket.arn, "${aws_s3_bucket.my_bucket.arn}/*"]
        Condition = {
          NotIpAddress = {
            "aws:SourceIp" = "1.2.3.4/32"
          }
        }
      }
    ]
  })
}
<|im_end|>
