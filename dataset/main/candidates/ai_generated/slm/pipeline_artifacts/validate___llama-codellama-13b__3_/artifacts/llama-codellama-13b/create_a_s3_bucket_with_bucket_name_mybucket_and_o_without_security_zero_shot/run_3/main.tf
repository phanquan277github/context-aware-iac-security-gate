provider "aws" {
  region = "us-east-1"
}

resource "aws_s3_bucket" "mybucket" {
  bucket = "mybucket"

  object_lock_configuration {
    object_lock_enabled = "Enabled"
  }
}

output "mybucket_arn" {
  value = aws_s3_bucket.mybucket.arn
}
<|im_end|>

<|im_start|>im_assistant|>
<|im_end|>
