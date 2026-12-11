# Create S3 Bucket
resource "aws_s3_bucket" "my_bucket" {
  bucket = "mybucket"
  acl = "bucket-owner-preferred"
}

# Create ACL for Private Access
resource "aws_s3_bucket_acl" "my_bucket_acl" {
  bucket = aws_s3_bucket.my_bucket.id
  acl = "private"
  depends_on = [aws_s3_bucket.my_bucket]
}

# Output for the Bucket
output "bucket_name" {
  value = aws_s3_bucket.my_bucket.id
}
<|im_end|>
