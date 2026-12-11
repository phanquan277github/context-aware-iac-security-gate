resource "aws_s3_bucket" "b" {
 bucket = "p8-independent-fixture-bucket"
}
resource "aws_s3_bucket_public_access_block" "pab" {
 bucket = aws_s3_bucket.b.id
 block_public_acls = true
 ignore_public_acls = true
 block_public_policy = true
 restrict_public_buckets = true
}
resource "aws_s3_bucket_server_side_encryption_configuration" "sse" {
 bucket = aws_s3_bucket.b.id
 rule {
  apply_server_side_encryption_by_default {
   sse_algorithm = "aws:kms"
  }
 }
}
