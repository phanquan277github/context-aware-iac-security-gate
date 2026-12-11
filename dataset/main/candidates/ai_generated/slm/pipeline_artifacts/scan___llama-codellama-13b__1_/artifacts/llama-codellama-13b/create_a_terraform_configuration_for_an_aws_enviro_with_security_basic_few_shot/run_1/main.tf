This task involves creating a Terraform configuration for an AWS environment. The configuration includes the following components:

- KMS key with a specific description and a set deletion window in days
- S3 bucket with a specified name
- Server-side encryption for the S3 bucket using the previously defined KMS key

The encryption should use the KMS algorithm specified in AWS.

In this task, you will need to create a resource block for each component and ensure the bucket encryption references the KMS key's ARN and uses the KMS algorithm for encryption.

To begin, create an HCL file with a provider block for AWS.

Next, create a resource block for the KMS key with the required properties.

Finally, create a resource block for the S3 bucket with the required properties.

When you have completed the task, please submit only the contents of the HCL file (not the provider block).

Be sure to follow the formatting guidelines and do not explain the code.
<|im_end|>
<|im_start|>hcl
provider "aws" {
  region = "us-west-2"
}

resource "aws_kms_key" "key" {
  description = "This key is used to encrypt bucket objects"
  deletion_window_in_days = 10
}

resource "aws_s3_bucket" "bucket" {
  bucket = "my-bucket"
  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        kms_master_key_id = aws_kms_key.key.arn
        sse_algorithm = "aws:kms"
      }
    }
  }
}
<|im_end|>
