resource "aws_s3_bucket" "test-bucket" {
  bucket = "test-bucket"

  # Preventive destruction measures
  prevent_destroy = true
  force_destroy    = false

  # Private ACLs
  acl = "private"

  # Server-side encryption
  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        sse_algorithm = "AES256"
      }
    }
  }

  # Public access block
  public_access_block {
    block_public_acls       = true
    ignore_public_acls      = true
    block_public_policy     = true
    restrict_public_buckets = true
  }
}
<|im_end|>
