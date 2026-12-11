# AWS provider
provider "aws" {
  region = "us-west-2"
}

# S3 bucket with public access block
resource "aws_s3_bucket" "public_bucket" {
  bucket        = "public-bucket"
  acl           = "public-read"
  force_destroy = true

  public_access_block {
    block_public_acls   = true
    ignore_public_acls  = true
    block_public_policy = true
  }
}
