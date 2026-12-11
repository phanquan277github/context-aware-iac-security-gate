resource "aws_s3_bucket" "example" {
  bucket = "test-bucket"

  # Preventive destruction measures
  force_destroy = true

  # Private ACLs
  acl = "private"

  # AES256 server-side encryption
  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        sse_algorithm = "AES256"
      }
    }
  }

  # Public access block
  public_access_block_configuration {
    block_public_acls = true
    ignore_public_acls = true
    block_public_policy = true
    restrict_public_buckets = true
  }
}
