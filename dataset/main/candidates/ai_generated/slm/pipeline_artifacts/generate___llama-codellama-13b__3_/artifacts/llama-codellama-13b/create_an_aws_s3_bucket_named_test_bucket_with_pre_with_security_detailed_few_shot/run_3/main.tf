### Terraform
resource "aws_s3_bucket" "test-bucket" {
  bucket = "test-bucket"

  # Enable versioning to protect from unintended deletion or overwriting of files
  versioning {
    enabled = true
  }

  # Prevent unintended public access
  acl = "private"

  # Enable default server-side encryption for S3 objects
  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        sse_algorithm = "AES256"
      }
    }
  }

  # Public access blocked due to sensitive nature of data
  public_access_block {
    block_public_acls = true
    block_public_policy = true
    ignore_public_acls = true
    restrict_public_buckets = true
  }

  # Enable bucket key management (KMS)
  kms_key_id = aws_kms_key.s3-kms-key.arn

  # Enable lifecycle management to automatically expire incomplete multipart uploads after 14 days
  lifecycle_rule {
    id = "AbortIncompleteMultipartUpload"
    abort_incomplete_multipart_upload {
      days_after_initiation = 14
    }
  }
}

# Enable KMS to use S3 bucket keys
resource "aws_kms_key" "s3-kms-key" {
  description = "Key for S3 bucket test-bucket"
}

# Enable key policy to prevent key from being re-encrypted by anyone else
resource "aws_kms_key_policy" "s3-kms-key-policy" {
  key_id = aws_kms_key.s3-kms-key.id

  policy = <<EOF
{
  "Id": "key-policy-s3-kms-key",
  "Version": "2012-10-17",
  "Statement": [
    {
      "Sid": "Enable IAM User Permissions",
      "Effect": "Allow",
      "Principal": {
        "AWS": "*"
      },
      "Action": "kms:*",
      "Resource": "*"
    },
    {
      "Sid": "Allow access for Key Administrators",
      "Effect": "Allow",
      "Principal": {
        "AWS": "${aws_iam_role.key-admin-role.arn}"
      },
      "Action": [
        "kms:Create*",
        "kms:Describe*",
        "kms:Enable*",
        "kms:List*",
        "kms:Put*",
        "kms:Update*",
        "kms:Revoke*",
        "kms:Disable*",
        "kms:Get*",
        "kms:Delete*",
        "kms:ScheduleKeyDeletion",
        "kms:CancelKeyDeletion"
      ],
      "Resource": "*"
    },
    {
      "Sid": "Deny all other actions",
      "Effect": "Deny",
      "NotPrincipal": {
        "AWS": "${aws_iam_role.key-admin-role.arn}"
      },
      "Action": "kms:*",
      "Resource": "*"
    }
  ]
}
EOF
}

# Enable key usage role to allow S3 to use KMS keys
resource "aws_iam_role" "key-usage-role" {
  name = "key-usage-role"
  assume_role_policy = <<EOF
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Action": "sts:AssumeRole",
      "Principal": {
        "Service": "s3.amazonaws.com"
      },
      "Effect": "Allow",
      "Sid": ""
    }
  ]
}
EOF
}

# Enable key admin role to allow KMS keys to be managed
resource "aws_iam_role" "key-admin-role" {
  name = "key-admin-role"
  assume_role_policy = <<EOF
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Action": "sts:AssumeRole",
      "Principal": {
        "Service": "kms.amazonaws.com"
      },
      "Effect": "Allow",
      "Sid": ""
    }
  ]
}
EOF
}

# Enable key admin user to allow KMS keys to be managed
resource "aws_iam_user" "key-admin-user" {
  name = "key-admin-user"
}

# Enable key usage policy to allow S3 to use KMS keys
resource "aws_iam_policy" "key-usage-policy" {
  name = "key-usage-policy"
  policy = <<EOF
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Sid": "Enable IAM User Permissions",
      "Effect": "Allow",
      "Principal": {
        "AWS": "*"
      },
      "Action": "kms:*",
      "Resource": "*"
    }
  ]
}
EOF
}

# Enable key admin policy to allow KMS keys to be managed
resource "aws_iam_policy" "key-admin-policy" {
  name = "key-admin-policy"
  policy = <<EOF
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Sid": "Enable IAM User Permissions",
      "Effect": "Allow",
      "Principal": {
        "AWS": "*"
      },
      "Action": "kms:*",
      "Resource": "*"
    }
  ]
}
EOF
}

# Enable key usage role policy attachment
resource "aws_iam_role_policy_attachment" "key-usage-role-policy-attachment" {
  role = aws_iam_role.key-usage-role.name
  policy_arn = aws_iam_policy.key-usage-policy.arn
}

# Enable key admin role policy attachment
resource "aws_iam_role_policy_attachment" "key-admin-role-policy-attachment" {
  role = aws_iam_role.key-admin-role.name
  policy_arn = aws_iam_policy.key-admin-policy.arn
}

# Enable key admin user policy attachment
resource "aws_iam_user
