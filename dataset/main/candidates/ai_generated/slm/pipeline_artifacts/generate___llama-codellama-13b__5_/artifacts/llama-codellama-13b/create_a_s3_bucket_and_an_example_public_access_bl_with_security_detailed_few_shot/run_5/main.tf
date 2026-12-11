# provider configuration
provider "aws" {
  region = "us-east-1"
}

# S3 bucket
resource "aws_s3_bucket" "example" {
  bucket = "example-s3-bucket"
  acl    = "private"

  # example public access block
  public_access_block {
    block_public_acls       = true
    block_public_policy     = true
    ignore_public_acls      = true
    restrict_public_buckets = true
  }
}
