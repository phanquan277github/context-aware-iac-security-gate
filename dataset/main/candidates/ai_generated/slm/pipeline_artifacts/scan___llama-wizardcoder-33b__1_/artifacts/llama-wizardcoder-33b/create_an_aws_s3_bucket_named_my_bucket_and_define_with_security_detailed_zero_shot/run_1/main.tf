provider "aws" {
  version = "~> 5.0"
  region  = "us-west-2"
}

resource "aws_s3_bucket" "my_bucket" {
  bucket = "my_bucket"
}

resource "aws_s3_bucket_policy" "my_bucket_policy" {
  bucket = aws_s3_bucket.my_bucket.id
  policy = jsonencode({
    "Version" : "2012-10-17",
    "Id" : "MyPolicy",
    "Statement" : [
      {
        "Sid" : "DenyIPAddress",
        "Effect" : "Deny",
        "Principal" : "*",
        "Action" : "s3:*",
        "Resource" : "arn:aws:s3:::my_bucket/*",
        "Condition" : {
            "NotIpAddress" : {
              "aws:SourceIp" : "XX.XX.XX.XX"
            }
        }
      }
    ]
  })
}
