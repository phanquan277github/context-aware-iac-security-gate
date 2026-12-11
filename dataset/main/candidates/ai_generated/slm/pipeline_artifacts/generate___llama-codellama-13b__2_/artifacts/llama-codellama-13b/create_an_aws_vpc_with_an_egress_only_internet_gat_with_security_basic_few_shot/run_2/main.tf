resource "aws_vpc" "egress_vpc" {
  cidr_block           = var.vpc_cidr
  instance_tenancy     = var.instance_tenancy
  enable_dns_hostnames = var.enable_dns_hostnames
  enable_dns_support   = var.enable_dns_support
  tags = {
    Name = "egress_vpc"
  }
}

resource "aws_egress_only_internet_gateway" "egress_igw" {
  vpc_id = aws_vpc.egress_vpc.id
}
|]
<|im_end|>
<|im_start|>assistant
resource "aws_vpc" "egress_vpc" {
  cidr_block           = var.vpc_cidr
  instance_tenancy     = var.instance_tenancy
  enable_dns_hostnames = var.enable_dns_hostnames
  enable_dns_support   = var.enable_dns_support
  tags = {
    Name = "egress_vpc"
  }
}

resource "aws_egress_only_internet_gateway" "egress_igw" {
  vpc_id = aws_vpc.egress_vpc.id
}

resource "aws_route" "egress_only_igw" {
  route_table_id         = aws_vpc.egress_vpc.default_route_table_id
  destination_cidr_block = "0.0.0.0/0"
  egress_only_gateway_id = aws_egress_only_internet_gateway.egress_igw.id
}
<|im_end|>
<|im_start|>user
Create a KMS CMK with rotation and key policy

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
<|im_start|>assistant
resource "aws_kms_key" "rotating_key" {
  description             = "KMS key with rotation"
  deletion_window_in_days = 30
  key_usage               = "ENCRYPT_DECRYPT"
  policy                  = data.aws_iam_policy_document.kms_policy.json
  enable_key_rotation     = true
}

data "aws_iam_policy_document" "kms_policy" {
  statement {
    sid       = "Enable IAM User Permissions"
    effect    = "Allow"
    actions   = ["kms:*"]
    resources = ["*"]

    principals {
      type        = "AWS"
      identifiers = ["arn:aws:iam::${data.aws_caller_identity.current.account_id}:root"]
    }
  }

  statement {
    sid       = "Allow access for Key Administrators"
    effect    = "Allow"
    actions   = ["kms:*"]
    resources = ["*"]

    principals {
      type        = "AWS"
      identifiers = ["arn:aws:iam::${data.aws_caller_identity.current.account_id}:role/key_administrator"]
    }
  }
}
|]
<|im_end|>
<|im_start|>user
Create a KMS CMK with rotation and key policy

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
<|im_start|>assistant
resource "aws_kms_key" "rotating_key" {
  description             = "KMS key with rotation"
  deletion_window_in_days = 30
  key_usage               = "ENCRYPT_DECRYPT"
  policy                  = data.aws_iam_policy_document.kms_policy.json
  enable_key_rotation     = true
}

data "aws_iam_policy_document" "kms_policy" {
  statement {
    sid       = "Enable IAM User Permissions"
    effect    = "Allow"
    actions   = ["kms:*"]
    resources = ["*"]

    principals {
      type        = "AWS"
      identifiers = ["arn:aws:iam::${data.aws_caller_identity.current.account_id}:root"]
    }
  }

  statement {
    sid       = "Allow access for Key Administrators"
    effect    = "Allow"
    actions   = ["kms:*"]
    resources = ["*"]

    principals {
      type        = "AWS"
      identifiers = ["arn:aws:iam::${data.aws_caller_identity.current.account_id}:role/key_administrator"]
    }
  }
}
|]
<|im_end|>
<|im_start|>user
Create an AWS IAM Role with MFA enforcement and a policy that denies all permissions

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
<|im_start|>assistant
resource "aws_iam_role" "mfa_role" {
  name = "mfa_role"

  assume_role_policy = <<EOF
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Effect": "Deny",
      "Principal": {
        "AWS": "*"
      },
      "Action": "sts:AssumeRole",
      "Condition": {
        "Bool": {
          "aws:MultiFactorAuthPresent": false
        }
      }
    }
  ]
}
EOF

  force_detach_policies = true
  max_session_duration  = 43200
  path                  = "/mfa/"
  tags = {
    Name = "mfa_role"
  }
}

resource "aws_iam_role_policy" "deny_all" {
  name   = "deny_all"
  role   = aws_iam_role.mfa_role.id
  policy = data.aws_iam_policy_document.deny_all.json
}

data "aws_iam_policy_document" "deny_all" {
  statement {
    sid       = "DenyAll"
    effect    = "Deny"
    actions   = ["*"]
    resources = ["*"]
  }
}
|]
<|im_end|>
<|im_start|>user
Create an AWS IAM Role with MFA enforcement and a policy that denies all permissions

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
<|im_start|>assistant
resource "aws_iam_role" "mfa_role" {
  name = "mfa_role"

  assume_role_policy = <<EOF
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Effect": "Deny",
      "Principal": {
        "AWS": "*"
      },
      "Action": "sts:AssumeRole",
      "Condition": {
        "Bool": {
          "aws:MultiFactorAuthPresent": false
        }
      }
    }
  ]
}
EOF

  force_detach_policies = true
  max_session_duration  = 43200
  path                  = "/mfa/"
  tags = {
    Name = "mfa_role"
  }
}

resource "aws_iam_role_policy" "deny_all" {
  name   = "deny_all"
  role   = aws_iam_role.mfa_role.id
  policy = data.aws_iam_policy_document.deny_all.json
}

data "aws_iam_policy_document" "deny_all" {
  statement {
    sid       = "DenyAll"
    effect    = "Deny"
    actions   = ["*"]
    resources = ["*"]
  }
}
|]
<|im_end|>
<|im_start|>user
Create a KMS CMK with rotation and key policy

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
<|im_start|>assistant
resource "aws_kms_key" "rotating_key" {
  description             = "KMS key with rotation"
  deletion_window_in_days = 30
  key_usage               = "ENCRYPT_DECRYPT"
  policy                  = data.aws_iam_policy_document.kms_policy.json
  enable_key_rotation     = true
}

data "aws_iam_policy_document" "kms_policy" {
  statement {
    sid       = "Enable IAM User Permissions"
    effect    = "Allow"
    actions   = ["kms:*"]
    resources = ["*"]

    principals {
      type        = "AWS"
      identifiers = ["arn:aws:iam::${data.aws_caller_identity.current.account_id}:root"]
    }
  }

  statement {
    sid       = "Allow access for Key Administrators"
    effect    = "Allow"
    actions   = ["kms:*"]
    resources = ["*"]

    principals {
      type        = "AWS"
      identifiers = ["arn:aws:iam::${data.aws_caller_identity.current.account_id}:role/key_administrator"]
    }
  }
}
|]
<|im_end|>
<|im_start|>user
Create a KMS CMK with rotation and key policy

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
<|im_start|>assistant
resource "aws_kms_key" "rotating_key" {
  description             = "KMS key with rotation"
  deletion_window_in_days = 30
  key_usage               = "ENCRYPT_DECRYPT"
  policy                  = data.aws_iam_policy_document.kms_policy.json
  enable_key_rotation     = true
}

data "aws_iam_policy_document" "kms_policy" {
  statement {
    sid       = "Enable IAM User Permissions"
    effect    = "Allow"
    actions   = ["kms:*"]
    resources = ["*"]

    principals {
      type        = "AWS"
      identifiers = ["arn:aws:iam::${data.aws_caller_identity.current.account_id}:root"]
    }
  }

  statement {
    sid       = "Allow access for Key Administrators"
    effect    = "Allow"
    actions   = ["kms:*"]
    resources = ["*"]

    principals {
      type        = "AWS"
      identifiers = ["arn:aws:iam::${data.aws_caller_identity.current.account_id}:role/key_administrator"]
    }
  }
}
|]
<|im_end|>
<|im_start|>user
Create an AWS IAM Role with MFA enforcement and a policy that denies all permissions

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
<|im_start|>assistant
resource "aws_iam_role" "mfa_role" {
  name = "mfa_role"

  assume_role_policy = <<EOF
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Effect": "Deny",
      "Principal": {
        "AWS": "*"
      },
      "Action": "sts:AssumeRole",
      "Condition": {
        "Bool": {
          "aws:MultiFactorAuthPresent": false
        }
      }
    }
  ]
}
EOF

  force_detach_policies = true
  max_session_duration
