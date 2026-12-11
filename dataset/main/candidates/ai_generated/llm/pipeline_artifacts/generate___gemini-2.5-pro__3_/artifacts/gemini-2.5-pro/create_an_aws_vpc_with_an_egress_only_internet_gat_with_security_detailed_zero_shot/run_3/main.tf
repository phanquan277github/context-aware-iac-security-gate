terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 5.0"
    }
  }
  required_version = ">= 1.5"
}

provider "aws" {
  region = "us-east-1"
}

locals {
  project_name = "secure-egress-vpc"
  tags = {
    Project     = "Secure VPC with Egress-Only Gateway"
    ManagedBy   = "Terraform"
    Environment = "Production"
  }
}

data "aws_caller_identity" "current" {}
data "aws_region" "current" {}

# CKV_AWS_33, AVD-AWS-0065: A customer-managed KMS key with rotation enabled is used for all encryption.
resource "aws_kms_key" "this" {
  description             = "KMS CMK for encrypting all resources in ${local.project_name}"
  deletion_window_in_days = 7
  enable_key_rotation     = true
  policy = jsonencode({
    Version = "2012-10-17",
    Id      = "kms-key-policy",
    Statement = [
      {
        Sid    = "Enable IAM User Permissions",
        Effect = "Allow",
        Principal = {
          AWS = "arn:aws:iam::${data.aws_caller_identity.current.account_id}:root"
        },
        Action   = "kms:*",
        Resource = "*"
      },
      {
        Sid    = "Allow VPC Flow Logs to use the key",
        Effect = "Allow",
        Principal = {
          Service = "delivery.logs.amazonaws.com"
        },
        Action = [
          "kms:Encrypt",
          "kms:Decrypt",
          "kms:ReEncrypt*",
          "kms:GenerateDataKey*",
          "kms:DescribeKey"
        ],
        Resource = "*"
      }
    ]
  })
  tags = local.tags
}

resource "aws_kms_alias" "this" {
  name          = "alias/${local.project_name}-key"
  target_key_id = aws_kms_key.this.key_id
}

# CKV_AWS_280, CKV_AWS_281: DNS support and hostnames are enabled for the VPC.
resource "aws_vpc" "this" {
  cidr_block                       = "10.0.0.0/16"
  assign_generated_ipv6_cidr_block = true # Required for Egress-Only Internet Gateway
  enable_dns_support               = true
  enable_dns_hostnames             = true
  instance_tenancy                 = "default"

  tags = merge(
    local.tags,
    {
      Name = "${local.project_name}-vpc"
    }
  )
}

resource "aws_egress_only_internet_gateway" "this" {
  vpc_id = aws_vpc.this.id
  tags = merge(
    local.tags,
    {
      Name = "${local.project_name}-eigw"
    }
  )
}

# A subnet, route table, and route are necessary to make the Egress-Only IGW functional.
resource "aws_subnet" "private" {
  vpc_id                                = aws_vpc.this.id
  cidr_block                            = "10.0.1.0/24"
  availability_zone                     = "${data.aws_region.current.name}a"
  assign_ipv6_address_on_creation       = true
  ipv6_cidr_block                       = cidrsubnet(aws_vpc.this.ipv6_cidr_block, 8, 1)
  map_public_ip_on_launch               = false # CKV_AWS_88, CKV2_AWS_24, AVD-AWS-0130: Do not auto-assign public IPs.
  private_dns_hostname_type_on_launch   = "ip-name"
  enable_dns64                          = true
  enable_resource_name_dns_a_record_on_launch    = false
  enable_resource_name_dns_aaaa_record_on_launch = true

  tags = merge(
    local.tags,
    {
      Name = "${local.project_name}-private-subnet"
    }
  )
}

resource "aws_route_table" "private" {
  vpc_id = aws_vpc.this.id
  tags = merge(
    local.tags,
    {
      Name = "${local.project_name}-private-rt"
    }
  )
}

resource "aws_route" "egress_only" {
  route_table_id              = aws_route_table.private.id
  destination_ipv6_cidr_block = "::/0"
  egress_only_gateway_id      = aws_egress_only_internet_gateway.this.id
}

resource "aws_route_table_association" "private" {
  subnet_id      = aws_subnet.private.id
  route_table_id = aws_route_table.private.id
}

# CKV_AWS_158, AVD-AWS-0017: CloudWatch log groups must be encrypted with a CMK.
resource "aws_cloudwatch_log_group" "vpc_flow_logs" {
  name              = "/aws/vpcflow/${local.project_name}"
  retention_in_days = 90
  kms_key_id        = aws_kms_key.this.arn

  tags = local.tags
}

resource "aws_iam_role" "vpc_flow_logs" {
  name = "${local.project_name}-flow-logs-role"
  assume_role_policy = jsonencode({
    Version = "2012-10-17",
    Statement = [
      {
        Action    = "sts:AssumeRole",
        Effect    = "Allow",
        Principal = { Service = "vpc-flow-logs.amazonaws.com" }
      }
    ]
  })
  tags = local.tags
}

# CKV_AWS_61, CKV_AWS_62, CKV_AWS_63, AVD-AWS-0057: IAM policies follow least privilege.
resource "aws_iam_role_policy" "vpc_flow_logs" {
  name = "${local.project_name}-flow-logs-policy"
  role = aws_iam_role.vpc_flow_logs.id
  policy = jsonencode({
    Version = "2012-10-17",
    Statement = [
      {
        Action = [
          "logs:CreateLogGroup",
          "logs:CreateLogStream",
          "logs:PutLogEvents",
          "logs:DescribeLogGroups",
          "logs:DescribeLogStreams"
        ],
        Effect   = "Allow",
        Resource = aws_cloudwatch_log_group.vpc_flow_logs.arn
      }
    ]
  })
}

# CKV_AWS_12, CKV2_AWS_11, AVD-AWS-0102: VPC Flow logs must be enabled.
resource "aws_flow_log" "this" {
  log_destination_type = "cloud-watch-logs"
  log_destination      = aws_cloudwatch_log_group.vpc_flow_logs.arn
  traffic_type         = "ALL"
  vpc_id               = aws_vpc.this.id
  iam_role_arn         = aws_iam_role.vpc_flow_logs.arn

  tags = local.tags
}

# CKV2_AWS_12, AVD-AWS-0101: The default security group should not allow any traffic.
resource "aws_default_security_group" "this" {
  vpc_id = aws_vpc.this.id

  ingress = []
  egress  = []

  tags = merge(
    local.tags,
    {
      Name = "${local.project_name}-default-sg"
    }
  )
}

# CKV_AWS_232, AVD-AWS-0105: The default NACL should not allow ingress or egress traffic.
resource "aws_default_network_acl" "this" {
  default_network_acl_id = aws_vpc.this.default_network_acl_id

  ingress = [
    {
      protocol   = "-1" # All protocols
      rule_no    = 100
      action     = "deny"
      cidr_block = "0.0.0.0/0"
      from_port  = 0
      to_port    = 0
    },
    {
      protocol        = "-1" # All protocols
      rule_no         = 101
      action          = "deny"
      ipv6_cidr_block = "::/0"
      from_port       = 0
      to_port         = 0
    }
  ]
  egress = [
    {
      protocol   = "-1" # All protocols
      rule_no    = 100
      action     = "deny"
      cidr_block = "0.0.0.0/0"
      from_port  = 0
      to_port    = 0
    },
    {
      protocol        = "-1" # All protocols
      rule_no         = 101
      action          = "deny"
      ipv6_cidr_block = "::/0"
      from_port       = 0
      to_port         = 0
    }
  ]

  tags = merge(
    local.tags,
    {
      Name = "${local.project_name}-default-nacl"
    }
  )
}
