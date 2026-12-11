variable "key_alias" {
  description = "The KMS Key alias to use for encrypting the EBS volume."
  type        = string
}

variable "bucket_name" {
  description = "The name of the S3 bucket."
  type        = string
}

resource "aws_s3_bucket" "example" {
  bucket = var.bucket_name

  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        sse_algorithm = "aws:kms"
        kms_master_key_id = aws_kms_key.example.key_id
      }
    }
  }
}

resource "aws_kms_key" "example" {
  enable_key_rotation = true
}

output "kms_key_id" {
  value = aws_kms_key.example.key_id
}
<|im_end|>
