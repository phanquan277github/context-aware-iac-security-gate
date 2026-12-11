<|t_aws|>
provider "aws" {
  region = "us-east-1"
}

# Create a bucket
resource "aws_s3_bucket" "test-bucket" {
  # Bucket name must be globally unique
  bucket = "test-bucket"
  acl    = "private"

  # Enable server-side encryption by default
  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        sse_algorithm = "AES256"
      }
    }
  }

  # Prevent public access
  public_access_block {
    block_public_acls       = true
    block_public_policy     = true
    ignore_public_acls      = true
    restrict_public_buckets = true
  }
}

output "bucket" {
  value = aws_s3_bucket.test-bucket
}
<|t_aws|>
<|im_end|>
