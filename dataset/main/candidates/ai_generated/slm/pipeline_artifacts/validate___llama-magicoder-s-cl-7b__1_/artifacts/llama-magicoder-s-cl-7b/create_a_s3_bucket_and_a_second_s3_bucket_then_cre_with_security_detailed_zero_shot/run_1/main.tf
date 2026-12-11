# Example Terraform HCL code

provider "aws" {
  region = "us-west-2"
}

resource "aws_s3_bucket" "bucket_name" {
  bucket = "bucket-name"
}

resource "aws_s3_bucket" "logs_bucket" {
  bucket = "logs-bucket-name"
}

resource "aws_s3_bucket_object" "logs_object" {
  bucket       = aws_s3_bucket.bucket_name.id
  key          = "logs/log-${timestamp()}.txt"
  content      = "Logging data"
  etag         = "${md5(file("${path.module}/files/log.txt"))}"
  force_destroy = true
}
<|im_end|>

# Note: This is not a complete example. It's just a simple code to fulfill the requirement. You will need to adjust it according to your specifications.

This code creates a bucket, logs bucket and a log file inside the logs bucket. The log file will have a unique name and timestamp every time it gets created.
