resource "aws_s3_bucket" "example" {
  bucket = "my-bucket"

  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        kms_master_key_id = "arn:aws:kms:us-east-1:123456789012:key/abcd1234-a123-456a-a12b-a123b4cd56ef"
        sse_algorithm     = "aws:kms"
      }
    }
  }
}

resource "aws_kms_key" "example" {
  description = "This key is used to encrypt bucket objects"

  policy = <<POLICY
{
  "Version": "2012-10-17",
  "Id": "kms-tf-1",
  "Statement": [
    {
      "Sid": "Enable IAM User Permissions",
      "Effect": "Allow",
      "Principal": {
        "AWS": "arn:aws:iam::123456789012:user/David"
      },
      "Action": [
        "kms:*",
        "kms:Decrypt"
      ],
      "Resource": "*"
    }
  ]
}
POLICY
}

provider "aws" {
  region = "us-west-2"
}

version = "~> 2.2"
<|im_end|>
