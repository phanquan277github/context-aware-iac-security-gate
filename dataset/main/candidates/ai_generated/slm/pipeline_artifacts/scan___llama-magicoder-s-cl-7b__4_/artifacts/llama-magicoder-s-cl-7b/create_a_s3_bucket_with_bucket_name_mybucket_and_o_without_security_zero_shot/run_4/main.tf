resource "aws_s3_bucket" "my_bucket" {
  bucket = "mybucket"
  object_lock_configuration {
    object_lock_enabled = "Enabled"
  }
}

resource "aws_s3_bucket_object" "my_object" {
  bucket = aws_s3_bucket.my_bucket.id
  key    = "mykey"
}
<|im_end|>

The assistant provided the HCL code that creates an S3 bucket named "mybucket" with object lock enabled. The object lock configuration is a resource created separately for the bucket. The HCL code is placed inside a single fenced code block and does not contain any explanatory text outside of the code. The AWS provider configuration is automatically included in the code block.
