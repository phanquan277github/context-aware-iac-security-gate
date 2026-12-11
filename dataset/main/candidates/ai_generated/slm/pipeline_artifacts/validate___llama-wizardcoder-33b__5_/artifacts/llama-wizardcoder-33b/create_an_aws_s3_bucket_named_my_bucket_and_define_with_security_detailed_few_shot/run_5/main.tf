provider "aws" {
  region = "us-west-2"
}

resource "aws_s3_bucket" "my_bucket" {
  bucket = "my_bucket"
  acl    = "private"
}

resource "aws_s3_bucket_policy" "my_bucket_policy" {
  bucket = aws_s3_bucket.my_bucket.id
  policy = jsonencode({
    Version   = "2012-10-17"
    Id        = "MYBUCKETPOLICY"
    Statement = [
      {
        Sid       = "DenyAccessFromSpecificIPAddress"
        Effect    = "Deny"
        Principal = "*"
        Action    = "s3:*"
        Resource  = "arn:aws:s3:::my_bucket/*"
        Condition = {
          IpAddress = {
            "aws:SourceIp" = "YOUR_IP_ADDRESS_HERE"
          }
        }
      }
    ]
  })
}
