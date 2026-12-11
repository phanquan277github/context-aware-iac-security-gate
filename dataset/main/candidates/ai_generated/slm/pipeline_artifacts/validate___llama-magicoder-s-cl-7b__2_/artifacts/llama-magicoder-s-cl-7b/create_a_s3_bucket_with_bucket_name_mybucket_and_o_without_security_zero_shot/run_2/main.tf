provider "aws" {
  version = ">= 5.0"
  region  = "your-region"
}

variable "bucket_name" {
  description = "The name of the bucket."
  type        = string
  default     = "mybucket"
}

resource "aws_s3_bucket" "example" {
  bucket = var.bucket_name
  object_lock_configuration {
    object_lock_enabled = "Enabled"
  }
}

output "bucket_name" {
  value = aws_s3_bucket.example.bucket
}
<|im_end|>
