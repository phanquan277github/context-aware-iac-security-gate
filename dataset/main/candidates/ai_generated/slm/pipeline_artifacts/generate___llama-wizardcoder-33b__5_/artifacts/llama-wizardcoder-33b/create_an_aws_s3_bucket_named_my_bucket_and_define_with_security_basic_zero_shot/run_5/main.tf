provider "aws" {
  region  = "us-west-2"
  version = "~> 2.0"
}

resource "aws_s3_bucket" "my_bucket" {
  bucket = "my_bucket"
}

resource "aws_s3_bucket_policy" "my_bucket_policy" {
  bucket = aws_s3_bucket.my_bucket.id
  policy = <<POLICY
{
  "Version": "2012-10-17",
  "Id": "MyBucketPolicy",
  "Statement": [
    {
      "Sid": "DenyAccessFromSpecificIP",
      "Effect": "Deny",
      "Principal": "*",
      "Action": "s3:*",
      "Resource": ["arn:aws:s3:::my_bucket", "arn:aws:s3:::my_bucket/*"],
      "Condition": {
        "IpAddress": {"aws:SourceIp": "123.123.123.123"}
      }
    }
  ]
}
POLICY
}
