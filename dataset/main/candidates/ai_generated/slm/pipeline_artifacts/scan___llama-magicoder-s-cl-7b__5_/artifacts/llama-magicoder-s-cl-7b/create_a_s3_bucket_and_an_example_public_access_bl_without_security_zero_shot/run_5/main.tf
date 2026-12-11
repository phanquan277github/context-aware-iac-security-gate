provider "aws" {
  version = ">= 5.0"
  region  = "us-west-2"
}

terraform {
  required_providers {
    aws = ">= 5.0"
  }
  required_version = ">= 1.5.0"
}

resource "aws_s3_bucket" "my_bucket" {
  bucket = "my-bucket"
  acl    = "public-read"

  tags = {
    Name = "My bucket"
  }
}

resource "aws_s3_bucket_public_access_block" "public_access_block" {
  bucket     = aws_s3_bucket.my_bucket.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

output "bucket_name" {
  value = aws_s3_bucket.my_bucket.bucket
}

output "bucket_domain_name" {
  value = aws_s3_bucket.my_bucket.bucket_domain_name
}
<|im_end|>

Note: This is just an example, real-world use cases could be much more complex and may require additional resources, conditionals and configurations.
