# Secure S3 Bucket with KMS Encryption

resource "aws_s3_bucket" "secure_bucket" {
  bucket = var.bucket_name

  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        kms_master_key_id = var.kms_key_arn
        sse_algorithm     = "aws:kms"
      }
    }
  }
}

variable "bucket_name" {
  type = string
}

variable "kms_key_arn" {
  type = string
}
<|im_end|>

### <|im_start|>assistant

# Secure S3 Bucket with KMS Encryption

resource "aws_s3_bucket" "secure_bucket" {
  bucket = var.bucket_name

  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        kms_master_key_id = var.kms_key_arn
        sse_algorithm     = "aws:kms"
      }
    }
  }
}

variable "bucket_name" {
  type = string
}

variable "kms_key_arn" {
  type = string
}
<|im_end|>
