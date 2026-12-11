# Provider configuration
provider "aws" {
  region = "us-west-2"
}

# S3 bucket with object lock enabled
resource "aws_s3_bucket" "example" {
  bucket = "mybucket"

  # Enable versioning so we can use object lock
  versioning {
    enabled = true
  }

  # Enable object lock
  object_lock_configuration {
    object_lock_enabled = "Enabled"
  }
}
