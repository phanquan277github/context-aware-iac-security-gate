# Generating Terraform Code

Terraform Version: >= 1.5.0
Provider AWS Version: >= 5.0

provider "aws" {
  region = "us-west-2"
}

variable "my_key" {
  description = "The KMS key ARN used to encrypt the S3 bucket"
  type        = string
}

resource "aws_s3_bucket" "my_bucket" {
  bucket = "my-bucket"

  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        kms_master_key_id = var.my_key
        sse_algorithm     = "aws:kms"
      }
    }
  }
}

output "bucket_name" {
  description = "Name of the created S3 bucket"
  value       = aws_s3_bucket.my_bucket.id
}
<|im_end|>
Please note that the given code may not be syntactically correct in certain cases. Always ensure to test your code before use.
