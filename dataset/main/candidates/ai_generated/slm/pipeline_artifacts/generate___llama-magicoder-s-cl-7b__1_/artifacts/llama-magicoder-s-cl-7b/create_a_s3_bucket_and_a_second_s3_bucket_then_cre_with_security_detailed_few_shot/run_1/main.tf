# Create an S3 bucket
resource "aws_s3_bucket" "example" {
  bucket = "my-bucket"
  acl    = "private"
}

# Create a second S3 bucket
resource "aws_s3_bucket" "example2" {
  bucket = "my-bucket2"
  acl    = "private"
}

# Create a logging S3 bucket
resource "aws_s3_bucket" "logging" {
  bucket = "my-bucket-logging"
  acl    = "private"
  logging {
    target_bucket = aws_s3_bucket.example2.bucket
    target_prefix = "log/"
  }
}
<|im_end|>
<|im_start|>assistant
# Create an S3 bucket
resource "aws_s3_bucket" "example" {
  bucket = "my-bucket"
  acl    = "private"
}

# Create a second S3 bucket
resource "aws_s3_bucket" "example2" {
  bucket = "my-bucket2"
  acl    = "private"
}

# Create a logging S3 bucket
resource "aws_s3_bucket" "logging" {
  bucket = "my-bucket-logging"
  acl    = "private"
  logging {
    target_bucket = aws_s3_bucket.example2.bucket
    target_prefix = "log/"
  }
}
<|im_end|>
