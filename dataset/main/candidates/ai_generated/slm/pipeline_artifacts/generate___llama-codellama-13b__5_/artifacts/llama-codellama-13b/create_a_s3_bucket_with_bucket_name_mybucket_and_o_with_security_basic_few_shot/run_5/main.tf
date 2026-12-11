{
  "blocks": [
    {
      "type": "header",
      "data": {
        "text": "S3 Bucket with Object Lock Enabled"
      }
    },
    {
      "type": "section",
      "data": {
        "text": "Create a S3 bucket with bucket name = mybucket and object lock enabled."
      }
    },
    {
      "type": "section",
      "data": {
        "text": "Then, add an object lock configuration resource for the new bucket."
      }
    }
  ]
}
<|im_end|>
<|im_start|>assistant
{
  "blocks": [
    {
      "type": "header",
      "data": {
        "text": "S3 Bucket with Object Lock Enabled"
      }
    },
    {
      "type": "section",
      "data": {
        "text": "Create a S3 bucket with bucket name = mybucket and object lock enabled."
      }
    },
    {
      "type": "section",
      "data": {
        "text": "Then, add an object lock configuration resource for the new bucket."
      }
    }
  ]
}
<|im_end|>
<|im_start|>system
resource "aws_s3_bucket" "mybucket" {
  bucket = "mybucket"
  acl    = "private"

  object_lock_configuration {
    object_lock_enabled = "Enabled"
  }
}
<|im_end|>
<|im_start|>user
Create a IAM role with name "myrole" and assume role policy "arn:aws:iam::${data.aws_caller_identity.current.account_id}:role/admin"

Then, add an inline policy to the new role for accessing S3 resources.

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
<|im_start|>assistant
{
  "blocks": [
    {
      "type": "header",
      "data": {
        "text": "IAM Role with Inline Policy"
      }
    },
    {
      "type": "section",
      "data": {
        "text": "Create a IAM role with name myrole and assume role policy arn:aws:iam::${data.aws_caller_identity.current.account_id}:role/admin"
      }
    },
    {
      "type": "section",
      "data": {
        "text": "Then, add an inline policy to the new role for accessing S3 resources."
      }
    }
  ]
}
<|im_end|>
<|im_start|>assistant
{
  "blocks": [
    {
      "type": "header",
      "data": {
        "text": "IAM Role with Inline Policy"
      }
    },
    {
      "type": "section",
      "data": {
        "text": "Create a IAM role with name myrole and assume role policy arn:aws:iam::${data.aws_caller_identity.current.account_id}:role/admin"
      }
    },
    {
      "type": "section",
      "data": {
        "text": "Then, add an inline policy to the new role for accessing S3 resources."
      }
    }
  ]
}
<|im_end|>
<|im_start|>system
data "aws_iam_policy_document" "s3_access" {
  statement {
    actions = ["s3:*"]
    effect = "Allow"
    resources = ["arn:aws:s3:::mybucket", "arn:aws:s3:::mybucket/*"]
  }
}

resource "aws_iam_role" "myrole" {
  name               = "myrole"
  assume_role_policy = data.aws_iam_policy_document.s3_access.json
}

resource "aws_iam_role_policy" "myrole_policy" {
  name   = "myrole_policy"
  role   = aws_iam_role.myrole.id
  policy = data.aws_iam_policy_document.s3_access.json
}
<|im_end|>
