resource "aws_s3_bucket" "secure_bucket" {
  bucket = var.bucket_name
  acl = "private"
}
