provider "aws" {
  region = "us-west-2"
  access_key = "myaccesskey"
  secret_key = "mysecretkey"
}

resource "aws_s3_bucket" "bucket" {
  bucket = "mybucketname-test"
  acl = "private"
  force_destroy = true
  versioning {
    enabled = true
  }
  lifecycle_rule {
    enabled = true
    noncurrent_version_expiration {
      days = 30
    }
  }
  policy = <<POLICY
{
  "Version": "2012-10-17",
  "Id": "Policy1475773965500",
  "Statement": [
    {
      "Sid": "Stmt1475773960600",
      "Effect": "Allow",
      "Principal": {
        "AWS": "arn:aws:iam::111122223333:user/Development/ObjectWriter"
      },
      "Action": "s3:PutObject",
      "Resource": "arn:aws:s3:::mybucketname-test/*"
    }
  ]
}
POLICY
}

resource "aws_s3_bucket" "web_bucket" {
  bucket = "mywebbucketname-test"
  acl = "public-read"
  force_destroy = true
  policy = <<POLICY
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Sid": "PublicReadGetObject",
      "Effect": "Allow",
      "Principal": "*",
      "Action": "s3:GetObject",
      "Resource": "arn:aws:s3:::mywebbucketname-test/*"
    }
  ]
}
POLICY
}
