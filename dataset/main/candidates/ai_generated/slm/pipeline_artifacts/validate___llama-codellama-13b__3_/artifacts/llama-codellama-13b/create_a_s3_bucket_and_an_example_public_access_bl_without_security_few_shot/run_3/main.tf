provider "aws" {
  region = "us-east-1"
}

resource "aws_s3_bucket" "main" {
  bucket = "my-s3-bucket"
  acl    = "public-read"

  tags = {
    Name        = "S3 Bucket"
    Description = "An example S3 bucket with public access block"
  }

  public_access_block {
    block_public_acls       = true
    block_public_policy     = true
    ignore_public_acls      = true
    restrict_public_buckets = true
  }
}
