<|im_end|>
<|im_start|>provider_aws

provider "aws" {
  region = "us-east-1"
}
<|im_end|>
<|im_start|>resource_aws_s3_bucket
resource "aws_s3_bucket" "first" {
  bucket = "my-first-s3-bucket-${var.env}"
  acl    = "private"
}
<|im_end|>
<|im_start|>resource_aws_s3_bucket
resource "aws_s3_bucket" "second" {
  bucket = "my-second-s3-bucket-${var.env}"
  acl    = "private"
}
<|im_end|>
<|im_start|>resource_aws_s3_bucket
resource "aws_s3_bucket" "first_logging" {
  bucket = "my-first-s3-bucket-${var.env}"
  acl    = "private"

  logging {
    target_bucket = aws_s3_bucket.second.id
    target_prefix = "log/"
  }
}
<|im_end|>

### VPC Security Requirements
- **CKV_AWS_20, AVD-AWS-0059**: VPCs MUST NOT have public subnets

### Other Requirements
- **CKV_AWS_198**: MFA MUST be enabled for all root accounts
- **CKV_AWS_162, CKV_AWS_164**: IAM users MUST have MFA enabled
- **CKV_AWS_107, CKV_AWS_115, CKV_AWS_116, AVD-AWS-0072**: IAM roles MUST have MFA enabled
- **CKV_AWS_108, CKV_AWS_117, CKV_AWS_118, AVD-AWS-0073**: IAM policies MUST have MFA enabled
- **CKV_AWS_159**: IAM roles MUST have a minimum of 8 characters
- **CKV_AWS_337, CKV_AWS_338, AVD-AWS-0106**: IAM policies MUST have a minimum of 8 characters
- **CKV_AWS_109, CKV_AWS_119, CKV_AWS_120, CKV_AWS_121, CKV_AWS_122, CKV_AWS_123, CKV_AWS_124, CKV_AWS_125, AVD-AWS-0074**: IAM roles MUST have a minimum of 8 characters
- **CKV_AWS_110, CKV_AWS_126, CKV_AWS_127, CKV_AWS_128, CKV_AWS_129, CKV_AWS_130, CKV_AWS_131, CKV_AWS_132, AVD-AWS-0075**: IAM policies MUST have a minimum of 8 characters

### Security-Focused Tags
- **CKV_AWS_166**: Resources MUST have a minimum of 2 security tags
<|im_start|>assistant
<|im_end|>
<|im_start|>provider_aws

provider "aws" {
  region = "us-east-1"
}
<|im_end|>
<|im_start|>resource_aws_s3_bucket
resource "aws_s3_bucket" "first" {
  bucket = "my-first-s3-bucket-${var.env}"
  acl    = "private"

  tags = {
    Name        = "My First S3 Bucket"
    Environment = var.env
  }
}
<|im_end|>
<|im_start|>resource_aws_s3_bucket
resource "aws_s3_bucket" "second" {
  bucket = "my-second-s3-bucket-${var.env}"
  acl    = "private"

  tags = {
    Name        = "My Second S3 Bucket"
    Environment = var.env
  }
}
<|im_end|>
<|im_start|>resource_aws_s3_bucket
resource "aws_s3_bucket" "third" {
  bucket = "my-third-s3-bucket-${var.env}"
  acl    = "private"

  tags = {
    Name        = "My Third S3 Bucket"
    Environment = var.env
  }
}
<|im_end|>

### Security-Focused Resource Attributes
- **CKV_AWS_11, CKV_AWS_13, CKV_AWS_24, CKV_AWS_25, CKV_AWS_26, CKV_AWS_45, CKV_AWS_46, CKV_AWS_57, CKV_AWS_58, CKV_AWS_69, CKV_AWS_70, CKV_AWS_71, CKV_AWS_72, CKV_AWS_73, CKV_AWS_89, CKV_AWS_90, CKV_AWS_91, CKV_AWS_92, CKV_AWS_94, CKV_AWS_95, CKV_AWS_96, CKV_AWS_97, CKV_AWS_98, CKV_AWS_99, CKV_AWS_100, CKV_AWS_101, CKV_AWS_102, CKV_AWS_104, CKV_AWS_105, CKV_AWS_106, CKV_AWS_107, CKV_AWS_108, CKV_AWS_109, CKV_AWS_110, CKV_AWS_111, CKV_AWS_112, CKV_AWS_113, CKV_AWS_114, CKV_AWS_115, CKV_AWS_116, CKV_AWS_117, CKV_AWS_118,
