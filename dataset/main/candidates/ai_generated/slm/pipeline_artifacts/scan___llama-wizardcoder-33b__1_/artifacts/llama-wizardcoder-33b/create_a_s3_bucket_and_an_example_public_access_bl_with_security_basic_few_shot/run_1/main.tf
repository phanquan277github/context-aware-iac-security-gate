# Configure the AWS Provider
provider "aws" {
  version = "~> 2.0"
  region  = "aws_region"
}

# Create an S3 Bucket
resource "aws_s3_bucket" "example" {
  bucket = "bucket_name"
  acl    = "private"

  tags = {
    Name        = "My bucket"
    Environment = "Dev"
  }
}

# Apply public access block to the S3 bucket
resource "aws_s3_bucket_public_access_block" "example" {
  bucket = aws_s3_bucket.example.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}
