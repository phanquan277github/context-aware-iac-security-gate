provider "aws" {
  region = "us-east-1"
}

data "aws_s3_bucket" "existing_bucket" {
  bucket = "my_bucket"
}

resource "aws_s3_bucket_policy" "policy" {
  bucket = data.aws_s3_bucket.existing_bucket.id

  policy = jsonencode({
    Version = "2012-10-17"
    Id      = "MyBucketPolicy"
    Statement = [
      {
        Sid    = "IPDeny"
        Effect = "Deny"
        Principal = "*"
        Action   = "s3:*"
        Resource = [data.aws_s3_bucket.existing_bucket.arn, data.aws_s3_bucket.existing_bucket.arn]
        Condition = {
          NotIpAddress = {
            aws:SourceIp = "54.214.242.100/32"
          }
        }
      }
    ]
  })
}
