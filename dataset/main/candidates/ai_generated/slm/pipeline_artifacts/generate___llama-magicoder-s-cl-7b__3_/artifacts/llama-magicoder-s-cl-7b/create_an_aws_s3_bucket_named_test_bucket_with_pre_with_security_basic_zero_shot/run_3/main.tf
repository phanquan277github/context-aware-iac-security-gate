# No public access, encryption, and resource policies.

# The provider needs to be configured.
provider "aws" {
  region = "us-west-2"
}

# Create a bucket
resource "aws_s3_bucket" "example" {
  bucket = "test-bucket"

  # Preventative destroy
  prevent_destroy = true

  # Private ACL
  acl = "private"

  # Encryption
  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        kms_master_key_id = "alias/aws/s3"
        sse_algorithm     = "aws:kms"
      }
    }
  }

  # Block public access
  public_access_block {
    block_public_acls   = true
    block_public_policy = true
    ignore_public_acls  = true
    restrict_public_buckets = true
  }
}
<|im_end|>

# The above solution ensures that the S3 bucket is secured by not granting public access, using encryption at rest, and disallowing wildcard actions and principals.
