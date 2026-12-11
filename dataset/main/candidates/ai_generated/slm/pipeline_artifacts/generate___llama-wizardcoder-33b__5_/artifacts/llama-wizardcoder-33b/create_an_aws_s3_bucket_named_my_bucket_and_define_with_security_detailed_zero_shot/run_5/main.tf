provider "aws" {
  version = "~> 5.0"
  region  = "us-west-2"  # set your desired region
}

resource "aws_s3_bucket" "my_bucket" {
  bucket = "my_bucket"
  acl    = "private"
}

resource "aws_s3_bucket_policy" "my_bucket_policy" {
  bucket = aws_s3_bucket.my_bucket.id
  policy = jsonencode({
    "Version" : "2012-10-17",
    "Id" : "MYBUCKETPOLICY",
    "Statement" : [
      {
        "Sid" : "DenyFromSpecificIP",
        "Effect" : "Deny",
        "Principal" : "*",
        "Action" : "s3:*",
        "Resource" : [
          "arn:aws:s3:::my_bucket",
          "arn:aws:s3:::my_bucket/*"
        ],
        "Condition" : {
          "NotIpAddress" : {
            "aws:SourceIp" : "SPECIFIED_IP_ADDRESS"
          }
        }
      }
    ]
  })
}
