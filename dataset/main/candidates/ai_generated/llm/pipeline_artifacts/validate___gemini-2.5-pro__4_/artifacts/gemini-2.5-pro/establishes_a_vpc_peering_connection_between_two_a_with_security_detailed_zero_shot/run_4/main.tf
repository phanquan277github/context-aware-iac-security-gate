terraform {
  required_version = ">= 1.5.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 5.0.0"
    }
  }
}

provider "aws" {
  region = "us-east-1"
}

locals {
  name_prefix = "secure-peering-demo"
  common_tags = {
    Terraform   = "true"
    Environment = "production"
    ManagedBy   = "Terraform"
  }
}

################################################################################
# KMS Key for Encryption
################################################################################

data "aws_caller_identity" "current" {}
data "aws_region" "current" {}

resource "aws_kms_key" "main" {
  description             = "Central KMS key for encrypting all supported resources."
  enable_key_rotation     = true
  deletion_window_in_days = 7
  tags                    = local.common_tags
}

resource "aws_kms_alias" "main" {
  name          = "alias/${local.name_prefix}-main"
  target_key_id = aws_kms_key.main.key_id
}

################################################################################
# IAM Role for VPC Flow Logs
################################################################################

data "aws_iam_policy_document" "flow_logs_assume_role" {
  statement {
    principals {
      type        = "Service"
      identifiers = ["vpc-flow-logs.amazonaws.com"]
    }
    actions = ["sts:AssumeRole"]
  }
}

resource "aws_iam_role" "flow_logs" {
  name               = "${local.name_prefix}-flow-logs-role"
  description        = "IAM Role for VPC Flow Logs to publish to CloudWatch Logs"
  assume_role_policy = data.aws_iam_policy_document.flow_logs_assume_role.json
  tags               = local.common_tags
}

data "aws_iam_policy_document" "flow_logs_policy" {
  statement {
    actions = [
      "logs:CreateLogGroup",
      "logs:CreateLogStream",
      "logs:PutLogEvents",
      "logs:DescribeLogGroups",
      "logs:DescribeLogStreams"
    ]
    resources = ["arn:aws:logs:${data.aws_region.current.name}:${data.aws_caller_identity.current.account_id}:log-group:*"]
  }
}

resource "aws_iam_role_policy" "flow_logs" {
  name   = "${local.name_prefix}-flow-logs-policy"
  role   = aws_iam_role.flow_logs.id
  policy = data.aws_iam_policy_document.flow_logs_policy.json
}

################################################################################
# CloudWatch Log Group for VPC Flow Logs
################################################################################

resource "aws_cloudwatch_log_group" "vpc_flow_logs" {
  name              = "/aws/vpc-flow-logs/${local.name_prefix}"
  retention_in_days = 90
  kms_key_id        = aws_kms_key.main.arn
  tags              = local.common_tags
}

################################################################################
# VPC - Base
################################################################################

resource "aws_vpc" "base" {
  cidr_block           = "10.1.0.0/24"
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = merge(local.common_tags, {
    Name = "${local.name_prefix}-base-vpc"
  })
}

resource "aws_subnet" "base" {
  vpc_id            = aws_vpc.base.id
  cidr_block        = "10.1.0.0/25"
  availability_zone = "${data.aws_region.current.name}a"

  tags = merge(local.common_tags, {
    Name = "${local.name_prefix}-base-subnet"
  })
}

resource "aws_default_security_group" "base" {
  vpc_id = aws_vpc.base.id

  # CKV2_AWS_12: Ensure default security group of VPC restricts all traffic
  # AVD-AWS-0106: Ensure default security group restricts all traffic and is not managed via aws_security_group
  ingress {
    description = "Disallow all inbound traffic by default"
    from_port   = -1
    to_port     = -1
    protocol    = "-1"
    cidr_blocks = []
    ipv6_cidr_blocks = []
    prefix_list_ids = []
    security_groups = []
    self = false
  }

  egress {
    description = "Disallow all outbound traffic by default"
    from_port   = -1
    to_port     = -1
    protocol    = "-1"
    cidr_blocks = []
    ipv6_cidr_blocks = []
    prefix_list_ids = []
    security_groups = []
    self = false
  }

  tags = merge(local.common_tags, {
    Name = "${local.name_prefix}-base-default-sg"
  })
}

resource "aws_network_acl" "base" {
  vpc_id = aws_vpc.base.id

  # CKV_AWS_232: Ensure no Network ACLs allow ingress from 0.0.0.0/0 to remote server administration ports
  # AVD-AWS-0105: A Network ACL should not allow ingress from all IPs to all ports
  # By creating an empty NACL, we implicitly deny all traffic, which is the most secure posture.
  # Rules must be added explicitly to allow desired traffic.

  tags = merge(local.common_tags, {
    Name = "${local.name_prefix}-base-nacl"
  })
}

resource "aws_network_acl_association" "base" {
  network_acl_id = aws_network_acl.base.id
  subnet_id      = aws_subnet.base.id
}

resource "aws_route_table" "base" {
  vpc_id = aws_vpc.base.id

  tags = merge(local.common_tags, {
    Name = "${local.name_prefix}-base-rt"
  })
}

resource "aws_route_table_association" "base" {
  subnet_id      = aws_subnet.base.id
  route_table_id = aws_route_table.base.id
}

resource "aws_flow_log" "base" {
  iam_role_arn         = aws_iam_role.flow_logs.arn
  log_destination      = aws_cloudwatch_log_group.vpc_flow_logs.arn
  log_destination_type = "cloud-watch-logs"
  traffic_type         = "ALL"
  vpc_id               = aws_vpc.base.id
  log_format           = "$${version} $${account-id} $${interface-id} $${srcaddr} $${dstaddr} $${srcport} $${dstport} $${protocol} $${packets} $${bytes} $${start} $${end} $${action} $${log-status} $${vpc-id} $${subnet-id} $${instance-id} $${tcp-flags} $${type} $${pkt-srcaddr} $${pkt-dstaddr} $${region} $${az-id} $${sublocation-type} $${sublocation-id} $${pkt-src-aws-service} $${pkt-dst-aws-service} $${flow-direction} $${traffic-path}"

  destination_options {
    file_format                = "plain-text"
    per_hour_partition         = true
    append_to_existing_file_path = false
  }

  tags = merge(local.common_tags, {
    Name = "${local.name_prefix}-base-flow-log"
  })
}

################################################################################
# VPC - Peer
################################################################################

resource "aws_vpc" "peer" {
  cidr_block           = "10.0.0.0/24"
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = merge(local.common_tags, {
    Name = "${local.name_prefix}-peer-vpc"
  })
}

resource "aws_subnet" "peer" {
  vpc_id            = aws_vpc.peer.id
  cidr_block        = "10.0.0.0/25"
  availability_zone = "${data.aws_region.current.name}b"

  tags = merge(local.common_tags, {
    Name = "${local.name_prefix}-peer-subnet"
  })
}

resource "aws_default_security_group" "peer" {
  vpc_id = aws_vpc.peer.id

  ingress {
    description = "Disallow all inbound traffic by default"
    from_port   = -1
    to_port     = -1
    protocol    = "-1"
    cidr_blocks = []
    ipv6_cidr_blocks = []
    prefix_list_ids = []
    security_groups = []
    self = false
  }

  egress {
    description = "Disallow all outbound traffic by default"
    from_port   = -1
    to_port     = -1
    protocol    = "-1"
    cidr_blocks = []
    ipv6_cidr_blocks = []
    prefix_list_ids = []
    security_groups = []
    self = false
  }

  tags = merge(local.common_tags, {
    Name = "${local.name_prefix}-peer-default-sg"
  })
}

resource "aws_network_acl" "peer" {
  vpc_id = aws_vpc.peer.id

  tags = merge(local.common_tags, {
    Name = "${local.name_prefix}-peer-nacl"
  })
}

resource "aws_network_acl_association" "peer" {
  network_acl_id = aws_network_acl.peer.id
  subnet_id      = aws_subnet.peer.id
}

resource "aws_route_table" "peer" {
  vpc_id = aws_vpc.peer.id

  tags = merge(local.common_tags, {
    Name = "${local.name_prefix}-peer-rt"
  })
}

resource "aws_route_table_association" "peer" {
  subnet_id      = aws_subnet.peer.id
  route_table_id = aws_route_table.peer.id
}

resource "aws_flow_log" "peer" {
  iam_role_arn         = aws_iam_role.flow_logs.arn
  log_destination      = aws_cloudwatch_log_group.vpc_flow_logs.arn
  log_destination_type = "cloud-watch-logs"
  traffic_type         = "ALL"
  vpc_id               = aws_vpc.peer.id
  log_format           = "$${version} $${account-id} $${interface-id} $${srcaddr} $${dstaddr} $${srcport} $${dstport} $${protocol} $${packets} $${bytes} $${start} $${end} $${action} $${log-status} $${vpc-id} $${subnet-id} $${instance-id} $${tcp-flags} $${type} $${pkt-srcaddr} $${pkt-dstaddr} $${region} $${az-id} $${sublocation-type} $${sublocation-id} $${pkt-src-aws-service} $${pkt-dst-aws-service} $${flow-direction} $${traffic-path}"

  destination_options {
    file_format                = "plain-text"
    per_hour_partition         = true
    append_to_existing_file_path = false
  }

  tags = merge(local.common_tags, {
    Name = "${local.name_prefix}-peer-flow-log"
  })
}

################################################################################
# VPC Peering
################################################################################

resource "aws_vpc_peering_connection" "pike" {
  peer_vpc_id = aws_vpc.peer.id
  vpc_id      = aws_vpc.base.id
  auto_accept = true # For same-account peering. Use aws_vpc_peering_connection_accepter for cross-account.

  tags = merge(local.common_tags, {
    Name = "pike"
    pike = "permissions"
  })
}

resource "aws_route" "base_to_peer" {
  route_table_id            = aws_route_table.base.id
  destination_cidr_block    = aws_vpc.peer.cidr_block
  vpc_peering_connection_id = aws_vpc_peering_connection.pike.id
}

resource "aws_route" "peer_to_base" {
  route_table_id            = aws_route_table.peer.id
  destination_cidr_block    = aws_vpc.base.cidr_block
  vpc_peering_connection_id = aws_vpc_peering_connection.pike.id
}
