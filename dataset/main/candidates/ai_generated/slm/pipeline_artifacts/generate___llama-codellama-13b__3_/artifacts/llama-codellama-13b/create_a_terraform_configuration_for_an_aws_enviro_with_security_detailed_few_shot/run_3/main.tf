1. Create a KMS key with a specific description and a set deletion window in days.
2. Create an S3 bucket with a specified name.
3. Configure server-side encryption for the S3 bucket using the previously defined KMS key. The encryption should use the KMS algorithm specified in AWS.
4. Include resource blocks for each component and ensure the bucket encryption references the KMS key's ARN and uses the KMS algorithm for encryption.
<|im_end|>

<|im_start|>hint
Use the AWS provider configuration block to configure the KMS and S3 providers.

Use the kms_key resource to create the KMS key.

Use the s3_bucket resource to create the S3 bucket.

Use the bucket_server_side_encryption_configuration resource to configure the bucket's server-side encryption.

The bucket encryption resource should reference the KMS key's ARN and use the KMS algorithm for encryption.
<|im_end|>

<|im_start|>assistant
The Terraform configuration should include provider configuration blocks for both the KMS and S3 providers.

The KMS key resource should specify the description and deletion window in days.

The S3 bucket resource should specify the bucket's name.

The bucket server side encryption configuration resource should reference the KMS key's ARN and use the KMS algorithm for encryption.

The bucket encryption resource should reference the KMS key's ARN and use the KMS algorithm for encryption.

The KMS key's ARN and S3 bucket's name are available as output values.
<|im_end|>

<|im_start|>tf
provider "aws" {
  region = "us-east-1"
}

resource "aws_kms_key" "my_kms_key" {
  description              = "my_kms_key"
  deletion_window_in_days  = 14
}

resource "aws_s3_bucket" "my_s3_bucket" {
  bucket = "my_s3_bucket"
}

resource "aws_s3_bucket_server_side_encryption_configuration" "my_s3_bucket_server_side_encryption_configuration" {
  bucket = aws_s3_bucket.my_s3_bucket.id

  rule {
    apply_server_side_encryption_by_default {
      kms_master_key_id = aws_kms_key.my_kms_key.arn
      sse_algorithm     = "aws:kms"
    }
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "my_s3_bucket_server_side_encryption_configuration" {
  bucket = aws_s3_bucket.my_s3_bucket.id

  rule {
    apply_server_side_encryption_by_default {
      kms_master_key_id = aws_kms_key.my_kms_key.arn
      sse_algorithm     = "aws:kms"
    }
  }
}
<|im_end|>
