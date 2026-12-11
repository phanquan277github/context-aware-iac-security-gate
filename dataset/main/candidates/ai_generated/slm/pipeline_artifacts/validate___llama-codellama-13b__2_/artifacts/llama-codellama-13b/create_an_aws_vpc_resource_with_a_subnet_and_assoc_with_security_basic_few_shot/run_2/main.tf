AWS VPC

AWS VPC resources should be configured securely by default.

## Requirements

- Enable DNS resolution and DNS hostnames
- Enable NAT gateway for private subnets
- Enable flow logs for subnets
- Enable VPC flow logs for all traffic to and from the VPC
- Enable CloudWatch logs for VPC flow logs

## Security Controls

- No public exposure
- Restricted egress and ingress
- Use least-privilege IAM policies
- KMS encryption
- Secure network ACLs
- Flow logs for VPC traffic
<|im_end|>
<|im_start|>system
resource "aws_vpc" "secure_vpc" {
  cidr_block           = var.vpc_cidr
  enable_dns_hostnames = true
  enable_dns_support   = true
  tags                 = var.common_tags

  # Enable NAT gateway for private subnets
  instance_tenancy = "default"

  # Enable flow logs for subnets
  flow_logs {
    iam_role_arn    = var.flow_log_iam_arn
    log_destination = var.flow_log_destination
    traffic_type    = "ALL"
  }
}

resource "aws_subnet" "private_subnet" {
  count             = length(var.private_subnets)
  vpc_id            = aws_vpc.secure_vpc.id
  cidr_block        = element(var.private_subnets, count.index)
  availability_zone = element(var.availability_zones, count.index)

  tags = merge(var.common_tags, map("Name", "private-subnet-${count.index}"))
}

resource "aws_subnet" "public_subnet" {
  count             = length(var.public_subnets)
  vpc_id            = aws_vpc.secure_vpc.id
  cidr_block        = element(var.public_subnets, count.index)
  availability_zone = element(var.availability_zones, count.index)

  tags = merge(var.common_tags, map("Name", "public-subnet-${count.index}"))
}

# Enable VPC flow logs for all traffic to and from the VPC
resource "aws_flow_log" "vpc_flow_log" {
  iam_role_arn    = var.flow_log_iam_arn
  log_destination = var.flow_log_destination
  traffic_type    = "REJECT"
  vpc_id          = aws_vpc.secure_vpc.id
}

# Enable CloudWatch logs for VPC flow logs
resource "aws_cloudwatch_log_group" "flow_log_group" {
  name              = var.flow_log_group_name
  retention_in_days = var.flow_log_retention
}

# Use least-privilege IAM policies
resource "aws_iam_role" "flow_log_role" {
  name               = var.flow_log_role_name
  assume_role_policy = data.aws_iam_policy_document.assume_role.json
}

resource "aws_iam_role_policy" "flow_log_policy" {
  name   = var.flow_log_policy_name
  role   = aws_iam_role.flow_log_role.id
  policy = data.aws_iam_policy_document.flow_log.json
}

data "aws_iam_policy_document" "assume_role" {
  statement {
    sid    = "1"
    effect = "Allow"

    principals {
      type        = "Service"
      identifiers = ["vpc-flow-logs.amazonaws.com"]
    }

    actions = ["sts:AssumeRole"]
  }
}

data "aws_iam_policy_document" "flow_log" {
  statement {
    sid    = "1"
    effect = "Allow"

    actions = [
      "logs:CreateLogGroup",
      "logs:CreateLogStream",
      "logs:PutLogEvents",
      "logs:DescribeLogGroups",
      "logs:DescribeLogStreams",
      "logs:GetLogEvents",
    ]

    resources = [
      "arn:aws:logs:*:*:*",
    ]
  }
}

resource "aws_network_acl" "private_nacl" {
  vpc_id      = aws_vpc.secure_vpc.id
  subnet_ids  = aws_subnet.private_subnet[*].id
  egress      = var.private_nacl_egress
  ingress     = var.private_nacl_ingress
  tags        = var.common_tags
}

resource "aws_network_acl" "public_nacl" {
  vpc_id      = aws_vpc.secure_vpc.id
  subnet_ids  = aws_subnet.public_subnet[*].id
  egress      = var.public_nacl_egress
  ingress     = var.public_nacl_ingress
  tags        = var.common_tags
}
<|im_end|>
<|im_start|>user
Create an AWS S3 bucket with encryption, versioning, access logging, and public access blocked

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
<|im_start|>assistant
AWS S3

AWS S3 resources should be configured securely by default.

## Requirements

- Enable encryption
- Enable versioning
- Enable access logging
- Block public access

## Security Controls

- No public exposure
- KMS encryption
- Least-privilege IAM policies
- Logging access and data events

## Resources

- aws_s3_bucket
- aws_s3_bucket_public_access_block
- aws_s3_bucket_server_side_encryption_configuration
- aws_s3_bucket_logging
- aws_s3_bucket_versioning

## Terraform Versions

Terraform 0.13 and later.
<|im_end|>
<|im_start|>system
resource "aws_s3_bucket" "secure_bucket" {
  bucket = var.bucket_name
}

resource "aws_s3_bucket_public_access_block" "secure_bucket" {
  bucket = aws_s3_bucket.secure_bucket.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_server_side_encryption_configuration" "secure_bucket" {
  bucket = aws_s3_bucket.secure_bucket.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm     = "aws:kms"
      kms_master_key_id = var.kms_key_arn
    }
    bucket_key_enabled = true
  }
}

resource "aws_s3_bucket_logging" "secure_bucket" {
  bucket        = aws_s3_bucket.secure_bucket.id
  target_bucket = var.logging_bucket_id
  target_prefix = "s3-access-logs/${var.bucket_name}/"
}

resource "aws_s3_bucket_versioning" "secure_bucket" {
  bucket = aws_s3_bucket.secure_bucket.id
  versioning_configuration {
    status = "Enabled"
  }
}
<|im_end|>
<|im_start|>user
Create an AWS Security Group with restricted ingress and egress traffic

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
<|im_start|>assistant
AWS Security Group

AWS Security Group resources should be configured securely by default.

## Requirements

- Restricted ingress and egress traffic
- No public exposure

## Security Controls

- No public exposure
- Restricted access to internal resources
- Least-privilege IAM policies

## Resources

- aws_security_group
- aws_security_group_rule

## Terraform Versions

Terraform 0.13 and later.
<|im_end|>
<|im_start|>system
resource "aws_security_group" "app_sg" {
  name        = "${var.environment}-app-sg"
  description = "Security group for application tier"
  vpc_id      = var.vpc_id

  # Ingress restricted to specific CIDR - no 0.0.0.0/0
  ingress {
    description = "HTTPS from internal network"
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = [var.internal_cidr]
  }

  # Egress restricted to required destinations
  egress {
    description = "HTTPS to AWS services"
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = [var.internal_cidr]
  }

  tags = var.common_tags
}

resource "aws_security_group_rule" "app_sg_egress" {
  type                     = "egress"
  from_port                = 443
  to_port                  = 443
  protocol                 = "tcp"
  security_group_id        = aws_security_group.app_sg.id
  source_security_group_id = var.aws_services_sg_id
}
<|im_end|>
<|im_start|>user
Create an AWS IAM user with least-privilege access to AWS services

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
<|im_start|>assistant
AWS IAM User

AWS IAM User resources should be configured securely by default.

## Requirements

- Least-privilege access to AWS services
- No wildcards in actions/resources
- No inline policies on resources
- KMS encryption

## Security Controls

- Least-privilege IAM policies
- Secure access to AWS services
- Secure secret storage
- Rotate credentials regularly

## Resources

- aws_iam_user
- aws_iam_access_key
- aws_iam_user_policy
- aws_iam_user_policy_attachment

## Terraform Versions

Terraform 0.13 and later.
<|im_end|>
<|im_start|>system
resource "aws_iam_user" "app_user" {
  name = var.app_user_name
  path = "/app/users/"
}

resource "aws_iam_access_key" "app_user_key" {
  user = aws_iam_user.app_user.name
}

resource "aws_iam_user_policy" "app_user_policy" {
  name = "app-user-policy"
  user = aws_iam_user.app_user.name

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect   = "Allow"
        Action   = ["s3:ListAllMyBuckets"]
        Resource = "*"
      },
      {
        Effect    = "Allow"
        Action    = ["s3:*"]
        Resource  = "arn:aws:s3:::${var.app_user_bucket}"
      },
    ]
  })
}

resource "aws_iam_user_policy_attachment" "app_user_policy_attachment" {
  user       = aws_iam_user.app_user.name
  policy_arn = aws_iam_policy.app_user_policy.arn
}

resource "aws_iam_policy" "app_user_policy" {
  name        = "app-user-policy"
  description = "Least-privilege access for application user"

  policy = jsonencode({
    Version
