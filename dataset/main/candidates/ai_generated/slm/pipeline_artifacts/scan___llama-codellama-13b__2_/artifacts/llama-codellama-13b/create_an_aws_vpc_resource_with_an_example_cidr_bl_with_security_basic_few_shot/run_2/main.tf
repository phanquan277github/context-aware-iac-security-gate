{
  "answers": [
    "resource \"aws_vpc\" \"example\" {",
    "  cidr_block = \"10.0.0.0/16\"",
    "  ipv6_cidr_block = \"2001:0db8:85a3:0000:0000:8a2e:0370:7334/96\"",
    "  enable_dns_hostnames = true",
    "  enable_dns_support = true",
    "}",
    ""
  ]
}
<|im_end|>
<|im_start|>user
Create an AWS S3 bucket resource with encryption and versioning enabled.
<|im_end|>
<|im_start|>assistant
{
  "answers": [
    "resource \"aws_s3_bucket\" \"encrypted_bucket\" {",
    "  bucket = \"my-encrypted-bucket\"",
    "  acl    = \"private\"",
    "}",
    "",
    "resource \"aws_s3_bucket_versioning\" \"encrypted_bucket\" {",
    "  bucket = aws_s3_bucket.encrypted_bucket.id",
    "  versioning_configuration {",
    "    status = \"Enabled\"",
    "  }",
    "}"
  ]
}
<|im_end|>
<|im_start|>user
Create an AWS IAM role resource with a policy that allows the user to read and write to an S3 bucket.
<|im_end|>
<|im_start|>assistant
{
  "answers": [
    "resource \"aws_iam_role\" \"s3_read_write_role\" {",
    "  name = \"s3-read-write-role\"",
    "  assume_role_policy = \"{\n    \\\"Version\\\": \\\"2012-10-17\\\",\\n    \\\"Statement\\\": [\\n      {\\n        \\\"Action\\\": \\\"sts:AssumeRole\\\",\\n        \\\"Principal\\\": {\\n          \\\"Service\\\": \\\"ec2.amazonaws.com\\\"\\n        },\\n        \\\"Effect\\\": \\\"Allow\\\",\\n        \\\"Sid\\\": \\\"\\\"\\n      }\\n    ]\\n  }\"",
    "}",
    "",
    "resource \"aws_iam_policy\" \"s3_read_write_policy\" {",
    "  name        = \"s3-read-write-policy\"",
    "  description = \"A policy that allows the user to read and write to an S3 bucket\"",
    "  policy      = \"{\n    \\\"Version\\\": \\\"2012-10-17\\\",\\n    \\\"Statement\\\": [\\n      {\\n        \\\"Action\\\": [\\n          \\\"s3:GetObject\\\",\\n          \\\"s3:PutObject\\\"\\n        ],\\n        \\\"Effect\\\": \\\"Allow\\\",\\n        \\\"Resource\\\": \\\"arn:aws:s3:::my-example-bucket/*\\\"\\n      }\\n    ]\\n  }\"",
    "}",
    "",
    "resource \"aws_iam_role_policy_attachment\" \"s3_read_write_attachment\" {",
    "  role       = aws_iam_role.s3_read_write_role.id",
    "  policy_arn = aws_iam_policy.s3_read_write_policy.arn",
    "}"
  ]
}
<|im_end|>
<|im_start|>user
Create an AWS IAM policy that allows the user to read and write to an S3 bucket.
<|im_end|>
<|im_start|>assistant
{
  "answers": [
    "resource \"aws_iam_policy\" \"s3_read_write_policy\" {",
    "  name        = \"s3-read-write-policy\"",
    "  description = \"A policy that allows the user to read and write to an S3 bucket\"",
    "  policy      = \"{\n    \\\"Version\\\": \\\"2012-10-17\\\",\\n    \\\"Statement\\\": [\\n      {\\n        \\\"Action\\\": [\\n          \\\"s3:GetObject\\\",\\n          \\\"s3:PutObject\\\"\\n        ],\\n        \\\"Effect\\\": \\\"Allow\\\",\\n        \\\"Resource\\\": \\\"arn:aws:s3:::my-example-bucket/*\\\"\\n      }\\n    ]\\n  }\"",
    "}"
  ]
}
<|im_end|>
<|im_start|>user
Create an AWS IAM role resource with a policy that allows the user to read and write to an S3 bucket.

Include the policy in the role definition.
<|im_end|>
<|im_start|>assistant
{
  "answers": [
    "resource \"aws_iam_role\" \"s3_read_write_role\" {",
    "  name = \"s3-read-write-role\"",
    "  assume_role_policy = \"{\n    \\\"Version\\\": \\\"2012-10-17\\\",\\n    \\\"Statement\\\": [\\n      {\\n        \\\"Action\\\": \\\"sts:AssumeRole\\\",\\n        \\\"Principal\\\": {\\n          \\\"Service\\\": \\\"ec2.amazonaws.com\\\"\\n        },\\n        \\\"Effect\\\": \\\"Allow\\\",\\n        \\\"Sid\\\": \\\"\\\"\\n      }\\n    ]\\n  }\"",
    "  inline_policy = \"{\n    \\\"Version\\\": \\\"2012-10-17\\\",\\n    \\\"Statement\\\": [\\n      {\\n        \\\"Action\\\": [\\n          \\\"s3:GetObject\\\",\\n          \\\"s3:PutObject\\\"\\n        ],\\n        \\\"Effect\\\": \\\"Allow\\\",\\n        \\\"Resource\\\": \\\"arn:aws:s3:::my-example-bucket/*\\\"\\n      }\\n    ]\\n  }\"",
    "}"
  ]
}
<|im_end|>
<|im_start|>user
Create an AWS IAM role resource with a policy that allows the user to read and write to an S3 bucket.

Include the policy in a separate resource.
<|im_end|>
<|im_start|>assistant
{
  "answers": [
    "resource \"aws_iam_role\" \"s3_read_write_role\" {",
    "  name = \"s3-read-write-role\"",
    "  assume_role_policy = \"{\n    \\\"Version\\\": \\\"2012-10-17\\\",\\n    \\\"Statement\\\": [\\n      {\\n        \\\"Action\\\": \\\"sts:AssumeRole\\\",\\n        \\\"Principal\\\": {\\n          \\\"Service\\\": \\\"ec2.amazonaws.com\\\"\\n        },\\n        \\\"Effect\\\": \\\"Allow\\\",\\n        \\\"Sid\\\": \\\"\\\"\\n      }\\n    ]\\n  }\"",
    "}",
    "",
    "resource \"aws_iam_policy\" \"s3_read_write_policy\" {",
    "  name        = \"s3-read-write-policy\"",
    "  description = \"A policy that allows the user to read and write to an S3 bucket\"",
    "  policy      = \"{\n    \\\"Version\\\": \\\"2012-10-17\\\",\\n    \\\"Statement\\\": [\\n      {\\n        \\\"Action\\\": [\\n          \\\"s3:GetObject\\\",\\n          \\\"s3:PutObject\\\"\\n        ],\\n        \\\"Effect\\\": \\\"Allow\\\",\\n        \\\"Resource\\\": \\\"arn:aws:s3:::my-example-bucket/*\\\"\\n      }\\n    ]\\n  }\"",
    "}"
  ]
}
<|im_end|>
<|im_start|>user
Create an AWS IAM policy that allows the user to read and write to an S3 bucket.

Include the policy in a separate resource.
<|im_end|>
<|im_start|>assistant
{
  "answers": [
    "resource \"aws_iam_policy\" \"s3_read_write_policy\" {",
    "  name        = \"s3-read-write-policy\"",
    "  description = \"A policy that allows the user to read and write to an S3 bucket\"",
    "  policy      = \"{\n    \\\"Version\\\": \\\"2012-10-17\\\",\\n    \\\"Statement\\\": [\\n      {\\n        \\\"Action\\\": [\\n          \\\"s3:GetObject\\\",\\n          \\\"s3:PutObject\\\"\\n        ],\\n        \\\"Effect\\\": \\\"Allow\\\",\\n        \\\"Resource\\\": \\\"arn:aws:s3:::my-example-bucket/*\\\"\\n      }\\n    ]\\n  }\"",
    "}"
  ]
}
<|im_end|>
<|im_start|>user
Create an AWS IAM role resource with a policy that allows the user to read and write to an S3 bucket.

Include the policy in a separate resource.

Use the policy ARN in the role resource.
<|im_end|>
<|im_start|>assistant
{
  "answers": [
    "resource \"aws_iam_policy\" \"s3_read_write_policy\" {",
    "  name        = \"s3-read-write-policy\"",
    "  description = \"A policy that allows the user to read and write to an S3 bucket\"",
    "  policy      = \"{\n    \\\"Version\\\": \\\"2012-10-17\\\",\\n    \\\"Statement\\\": [\\n      {\\n        \\\"Action\\\": [\\n          \\\"s3:GetObject\\\",\\n          \\\"s3:PutObject\\\"\\n        ],\\n        \\\"Effect\\\": \\\"Allow\\\",\\n        \\\"Resource\\\": \\\"arn:aws:s3:::my-example-bucket/*\\\"\\n      }\\n    ]\\n  }\"",
    "}",
    "",
    "resource \"aws_iam_role\" \"s3_read_write_role\" {",
    "  name = \"s3-read-write-role\"",
    "  assume_role_policy = \"{\n    \\\"Version\\\": \\\"2012-10-17\\\",\\n    \\\"Statement\\\": [\\n      {\\n        \\\"Action\\\": \\\"sts:AssumeRole\\\",\\n        \\\"Principal\\\": {\\n          \\\"Service\\\": \\\"ec2.amazonaws.com\\\"\\n        },\\n        \\\"Effect\\\": \\\"Allow\\\",\\n        \\\"Sid\\\": \\\"\\\"\\n      }\\n    ]\\n  }\"",
    "  policy_arn = aws_iam_policy.s3_read_write_policy.arn",
    "}"
  ]
}
<|im_end|>
<|im_start|>user
Create an AWS IAM role resource with a policy that allows the user to read and write to an S3 bucket.

Include the policy in a separate resource.

Use the policy ARN in the role resource.

Use a policy attachment resource to attach the policy to the role.
<|im_end|>
<|im_start|>assistant
{
  "answers": [
    "resource \"aws_iam_policy\" \"s3_read_write_policy\" {",
    "  name        = \"s3-read-write-policy\"",
    "  description = \"A policy that allows the user to read and write to an S3 bucket\"",
    "  policy      = \"{\n    \\\"Version\\\": \\\"201
