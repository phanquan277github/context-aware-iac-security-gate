# Configure AWS Provider
provider "aws" {
  region = "us-east-1"
  access_key = "ACCESS_KEY_HERE"
  secret_key = "SECRET_KEY_HERE"
}

# S3 Bucket Creation
resource "aws_s3_bucket" "mybucket" {
  bucket = "mybucket"
  acl    = "public-read"

  # Public access block configuration
  public_access_block {
    block_public_acls   = true
    ignore_public_acls  = true
    block_public_policy = true
    restrict_public_buckets = true
  }

  tags = {
    Name        = "Public S3 Bucket"
    Environment = "production"
  }
}
