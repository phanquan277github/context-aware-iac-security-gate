# Define provider configuration
provider "aws" {
  version = ">= 5.0"
  region  = "us-east-1"
}

# Define variables
variable "bucket_name" {
  description = "Name of the S3 bucket"
  type        = string
}

variable "key_id" {
  description = "ID of the KMS key"
  type        = string
}

# Create S3 bucket
resource "aws_s3_bucket" "my_bucket" {
  bucket = var.bucket_name
  region  = "us-east-1"

  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        kms_master_key_id = var.key_id
        sse_algorithm     = "aws:kms"
      }
    }
  }
}

# Output the bucket's domain
output "bucket_domain" {
  description = "The domain of the bucket"
  value = aws_s3_bucket.my_bucket.bucket_domain_name
}

# Output the bucket's ARN
output "bucket_arn" {
  description = "The ARN of the bucket"
  value = aws_s3_bucket.my_bucket.arn
}
<|im_end|>
