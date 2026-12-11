provider "aws" {
  region = "us-west-2"
}

resource "random_pet" "bucket" {
  length = 2
}

resource "aws_s3_bucket" "data" {
  bucket = "cloudgoat-data-${random_pet.bucket.id}"

  acl = "private"

  force_destroy = true

  tags = {
    Name        = "${random_pet.bucket.id}"
    Environment = "dev"
  }
}

resource "aws_s3_bucket" "web" {
  bucket = "cloudgoat-web-${random_pet.bucket.id}"

  acl = "private"

  force_destroy = true

  tags = {
    Name        = "${random_pet.bucket.id}"
    Environment = "dev"
  }
}

resource "aws_s3_bucket_public_access_block" "web" {
  bucket = aws_s3_bucket.web.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_object" "web_data" {
  bucket = aws_s3_bucket.web.id
  key    = "order_data2.csv"
  source = "local_file_path" # replace local_file_path with your local path
}

resource "aws_s3_bucket_policy" "web_policy" {
  bucket = aws_s3_bucket.web.id

  policy = <<POLICY
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Sid": "AllowPublicRead",
      "Effect": "Allow",
      "Principal": "*",
      "Action": "s3:GetObject",
      "Resource": "arn:aws:s3:::${aws_s3_bucket.web.id}/*"
    }
  ]
}
POLICY
}
