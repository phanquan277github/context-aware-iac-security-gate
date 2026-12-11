# Define the AWS provider
provider "aws" {
  region = "us-west-2"  # specify your preferred region
}

# Create the first S3 bucket
resource "aws_s3_bucket" "first_bucket" {
  bucket = "first-bucket-name"
}

# Create the second S3 bucket
resource "aws_s3_bucket" "second_bucket" {
  bucket = "second-bucket-name"
}

# Create the logging resource for the first S3 bucket
resource "aws_s3_bucket_logging" "first_bucket_logging" {
  bucket = aws_s3_bucket.first_bucket.id

  target_bucket = aws_s3_bucket.second_bucket.id
  target_prefix = "log/"
}
