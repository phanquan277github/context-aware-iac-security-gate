I need help with the following Terraform code.

resource "aws_kms_key" "example" {
  description = "Example KMS Key"
  deletion_window_in_days = 10
}

resource "aws_s3_bucket" "example" {
  bucket = "example"
}

resource "aws_s3_bucket_server_side_encryption_configuration" "example" {
  bucket = aws_s3_bucket.example.id
  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "aws:kms"
    }
  }
}

I am getting the following error when running terraform apply:

Error: Incorrect attribute value type

  on main.tf line 1, in resource "aws_s3_bucket_server_side_encryption_configuration":
   1: resource "aws_s3_bucket_server_side_encryption_configuration" "example" {

The attribute value is:

aws_kms_key.example

It has to be one of the possible values:

* aws_kms_key.example.arn
* aws_kms_key.example.id
* aws_kms_key.example.key_id

I am unsure of how to proceed. Any help is greatly appreciated.
<|im_end|>
