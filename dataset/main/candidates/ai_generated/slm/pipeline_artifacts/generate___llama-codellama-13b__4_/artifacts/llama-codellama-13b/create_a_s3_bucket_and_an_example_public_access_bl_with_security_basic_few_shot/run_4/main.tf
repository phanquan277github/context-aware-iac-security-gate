<|im_end|>
<|im_start|>user
resource "aws_s3_bucket" "secure-bucket" {
  bucket = "secure-bucket"
}

resource "aws_s3_bucket_public_access_block" "secure-bucket" {
  bucket = aws_s3_bucket.secure-bucket.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

provider "aws" {
  region = "us-east-1"
}
<|im_end|>
