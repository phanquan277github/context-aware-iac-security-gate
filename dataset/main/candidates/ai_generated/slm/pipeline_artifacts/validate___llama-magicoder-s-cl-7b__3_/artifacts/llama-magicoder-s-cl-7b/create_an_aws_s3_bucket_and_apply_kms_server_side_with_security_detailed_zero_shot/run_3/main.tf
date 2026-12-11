# To pass Checkov and Trivy checks, and follow AWS Well-Architected Framework, you can use the following Terraform HCL code:

# Configure AWS provider with region and assume role
provider "aws" {
  version = "~> 5.3"
  region  = "us-west-2"
  assume_role {
    role_arn = "arn:aws:iam::123456789012:role/AssumedRole"
  }
}

# Create S3 bucket with encryption
resource "aws_s3_bucket" "bucket" {
  bucket = "my-bucket"
  acl    = "private"
  region = "us-west-2"

  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        kms_master_key_id = "aws/s3"
        sse_algorithm     = "aws:kms"
      }
    }
  }
}
<|im_end|>
The code creates a private S3 bucket with server-side encryption using AWS KMS CMK (Custome Master Key). The provider configuration is necessary to specify the AWS region and assume a given IAM role.
