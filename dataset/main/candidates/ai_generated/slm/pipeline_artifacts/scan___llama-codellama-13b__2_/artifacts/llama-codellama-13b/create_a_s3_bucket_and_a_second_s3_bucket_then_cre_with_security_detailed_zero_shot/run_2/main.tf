Terraform code to create an S3 bucket and a second S3 bucket with a logging resource that stores logs in the second bucket with a key prefix of "log/".

provider "aws" {
  region = "us-east-1"
}

resource "aws_s3_bucket" "example" {
  bucket = "example-bucket"
  acl    = "private"
  tags = {
    Name = "example"
  }
}

resource "aws_s3_bucket" "logs" {
  bucket = "logs-bucket"
  acl    = "log-delivery-write"
  tags = {
    Name = "logs"
  }
}

resource "aws_s3_bucket_logging" "example_logging" {
  bucket = aws_s3_bucket.example.id

  target_bucket = aws_s3_bucket.logs.id
  target_prefix = "log/"
}

output "example_bucket_id" {
  value = aws_s3_bucket.example.id
}

output "logs_bucket_id" {
  value = aws_s3_bucket.logs.id
}

output "logging_bucket_id" {
  value = aws_s3_bucket.logs.id
}
<|im_end|>
