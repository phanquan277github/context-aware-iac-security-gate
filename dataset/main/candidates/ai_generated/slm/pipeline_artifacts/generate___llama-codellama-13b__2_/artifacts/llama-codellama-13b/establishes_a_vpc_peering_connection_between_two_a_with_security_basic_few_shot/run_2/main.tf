Establish a VPC peering connection between two AWS Virtual Private Clouds (VPCs).

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
<|im_start|>system
resource "aws_vpc_peering_connection" "pike" {
  vpc_id      = aws_vpc.peer.id
  peer_vpc_id = aws_vpc.base.id
  auto_accept = true

  tags = {
    pike = "permissions"
  }
}

resource "aws_vpc_peering_connection_accepter" "base" {
  vpc_peering_connection_id = aws_vpc_peering_connection.pike.id
  auto_accept               = true
}

resource "aws_route" "peer" {
  route_table_id            = aws_vpc.peer.main_route_table_id
  destination_cidr_block    = aws_vpc.base.cidr_block
  vpc_peering_connection_id = aws_vpc_peering_connection.pike.id
}

resource "aws_route" "base" {
  route_table_id            = aws_vpc.base.main_route_table_id
  destination_cidr_block    = aws_vpc.peer.cidr_block
  vpc_peering_connection_id = aws_vpc_peering_connection.pike.id
}

resource "aws_vpc" "peer" {
  cidr_block           = "10.0.0.0/24"
  instance_tenancy     = "default"
  enable_dns_hostnames = true
  enable_dns_support   = true

  tags = {
    Name = "peer"
  }
}

resource "aws_vpc" "base" {
  cidr_block           = "10.1.0.0/24"
  instance_tenancy     = "default"
  enable_dns_hostnames = true
  enable_dns_support   = true

  tags = {
    Name = "base"
  }
}
<|im_end|>
<|im_start|>user
AWS IAM users are granted access to AWS resources based on their permissions, roles, or groups. These users are authenticated using multi-factor authentication (MFA) to prevent unauthorized access.

AWS IAM roles are used by applications, services, and users that are not human users. These roles can be assigned to other roles or users to enable access to AWS resources.

AWS IAM policies are used to grant permissions to users, roles, and groups to access AWS resources. These policies are created using a JSON or YAML document.

IAM permissions, roles, and policies can be defined using Terraform HCL.

AWS IAM resources can be created using Terraform HCL.

AWS IAM roles can be assigned to users or groups using Terraform HCL.

AWS IAM policies can be attached to users, roles, and groups using Terraform HCL.

Generate valid Terraform HCL based on the user's infrastructure requirements.

Do not explain the code.

Include provider configuration when necessary.
<|im_end|>
<|im_start|>assistant
Generate valid Terraform HCL to create AWS IAM users, roles, and policies.

Do not explain the code.

Include provider configuration when necessary.
<|im_end|>
<|im_start|>system
resource "aws_iam_user" "user" {
  name = "user"
  path = "/"
}

resource "aws_iam_group" "group" {
  name = "group"
  path = "/"
}

resource "aws_iam_role" "role" {
  name = "role"
  path = "/"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action    = "sts:AssumeRole"
        Effect    = "Allow"
        Principal = {
          Service = "lambda.amazonaws.com"
        }
      },
    ]
  })
}

resource "aws_iam_policy" "policy" {
  name        = "policy"
  path        = "/"
  description = "IAM policy for accessing S3"

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action   = ["s3:*"]
        Effect   = "Allow"
        Resource = ["arn:aws:s3:::my-bucket", "arn:aws:s3:::my-bucket/*"]
      },
    ]
  })
}

resource "aws_iam_policy_attachment" "user" {
  name       = "user"
  users      = [aws_iam_user.user.name]
  policy_arn = aws_iam_policy.policy.arn
}

resource "aws_iam_policy_attachment" "group" {
  name       = "group"
  groups     = [aws_iam_group.group.name]
  policy_arn = aws_iam_policy.policy.arn
}

resource "aws_iam_policy_attachment" "role" {
  name       = "role"
  roles      = [aws_iam_role.role.name]
  policy_arn = aws_iam_policy.policy.arn
}
<|im_end|>
<|im_start|>user
The company's security team requires all incoming traffic to the production network to be encrypted using TLS/HTTPS.

The company requires all storage accounts to be encrypted with AWS-managed keys (SSE-S3).

The company requires all access keys to be rotated every 90 days.

The company requires all IAM users to have an active status.

Generate valid Terraform HCL based on the user's infrastructure requirements.

Do not explain the code.

Include provider configuration when necessary.
<|im_end|>
<|im_start|>assistant
Generate valid Terraform HCL to enforce security controls.

Do not explain the code.

Include provider configuration when necessary.
<|im_end|>
<|im_start|>system
resource "aws_security_group_rule" "https" {
  type              = "ingress"
  from_port         = 443
  to_port           = 443
  protocol          = "tcp"
  cidr_blocks       = ["0.0.0.0/0"]
  security_group_id = aws_security_group.sg.id
}

resource "aws_security_group_rule" "https-self" {
  type              = "ingress"
  from_port         = 443
  to_port           = 443
  protocol          = "tcp"
  security_group_id = aws_security_group.sg.id
}

resource "aws_kms_key" "kms_key" {
  description = "KMS key for S3 storage encryption"
}

resource "aws_s3_bucket" "bucket" {
  bucket = "bucket"

  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        sse_algorithm = "aws:kms"
      }
    }
  }
}

resource "aws_accessanalyzer_analyzer" "analyzer" {
  analyzer_name = "analyzer"
}

resource "aws_iam_user" "user" {
  name = "user"
  path = "/"
}

resource "aws_iam_access_key" "key" {
  user = aws_iam_user.user.name
  status = "Active"
}

resource "aws_iam_policy_attachment" "policy" {
  name       = "policy"
  users      = [aws_iam_user.user.name]
  policy_arn = "arn:aws:iam::aws:policy/SecurityAudit"
}
<|im_end|>
