resource "aws_s3_bucket_object" "example" {
  bucket  = "example"
  key     = "example"
  content = "example"
  kms_key_id = aws_kms_key_alias.example.arn
}

resource "aws_kms_key" "example" {
  description             = "Example"
  deletion_window_in_days = 7
}

resource "aws_kms_key_alias" "example" {
  name          = "example"
  target_key_id = aws_kms_key.example.key_id
}
