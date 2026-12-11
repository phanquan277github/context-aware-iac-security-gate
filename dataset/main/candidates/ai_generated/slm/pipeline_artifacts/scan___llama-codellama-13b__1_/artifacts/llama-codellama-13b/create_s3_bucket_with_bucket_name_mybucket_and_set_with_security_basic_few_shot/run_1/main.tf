resource "aws_s3_bucket" "mybucket" {
  bucket        = "mybucket"
  force_destroy = true

  # Use bucket owner preferred to set ownership control
  owner_id = data.aws_caller_identity.current.account_id

  # Bucket private access control
  acl = "private"
}

# Depends on bucket ownership control
resource "aws_s3_bucket_acl" "mybucket" {
  bucket = aws_s3_bucket.mybucket.id

  # Deny access to public
  access_control_policy {
    owner = {
      id = aws_s3_bucket.mybucket.owner_id
    }

    # No public access
    grants = []
  }
}
