# This code will generate a Terraform HCL code for S3 bucket with a deny access policy from a specified IP address

provider "aws" {
  region = "us-west-2"
}

resource "aws_s3_bucket" "my_bucket" {
  bucket = "my_bucket"
}

data "aws_canonical_user_id" "current" {}

data "aws_region" "current" {}

locals {
  source_ip_address = "1.2.3.4/32"
  aws_region       = data.aws_region.current.name
  current_time     = "${formatdate("YYYY-MM-DDTHH:mm:ssZ", local_timestamp())}"
}

resource "aws_s3_bucket_policy" "deny" {
  bucket = aws_s3_bucket.my_bucket.id

  policy = jsonencode({
    Version = "2012-10-17"
    Id      = "S3PolicyId-${local.current_time}"
    Statement = [
      {
        Sid     = "IPDeny"
        Effect  = "Deny"
        Principal = {
          AWS = "${data.aws_canonical_user_id.current.id}"
        }
        Action   = "s3:*",
        Resource = "arn:aws:s3:::${aws_s3_bucket.my_bucket.id}/*"
        Condition {
          IpAddress = {
            "aws:SourceIp" = "${local.source_ip_address}"
          }
        }
      },
    ]
  })
}
<|im_end|>
