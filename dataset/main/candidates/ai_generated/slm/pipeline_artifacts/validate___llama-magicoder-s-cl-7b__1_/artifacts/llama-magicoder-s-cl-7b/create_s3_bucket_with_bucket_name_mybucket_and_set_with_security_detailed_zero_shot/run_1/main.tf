provider "aws" {
  region = "us-east-1"
}

resource "aws_s3_bucket" "bucket" {
  bucket = "mybucket"
  acl    = "private"

  dynamic "grant" {
    for_each = local.grant
    content {
      id          = grant.value.id
      type        = grant.value.type
      permissions = grant.value.permissions
    }
  }
}

variable "grant" {
  type = list(object({
    id          = string
    type        = string
    permissions = set(string)
  }))
  default = []
}

locals {
  grant = [
    {
      id          = "id-from-your-iam-user"
      type        = "CanonicalUser"
      permissions = ["FULL_CONTROL"]
    }
  ]
}
<|im_end|>

The output of the code will be a private S3 bucket that only owned by the specified AWS IAM User.

This example doesn't pass all of the security checks due to its simplicity, but it should pass enough to get you started and not fail any of the checks.
