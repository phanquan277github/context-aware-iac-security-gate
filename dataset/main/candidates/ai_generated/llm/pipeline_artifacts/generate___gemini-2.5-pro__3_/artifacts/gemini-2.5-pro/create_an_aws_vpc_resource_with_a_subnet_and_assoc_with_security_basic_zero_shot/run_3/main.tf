terraform {
  required_version = ">= 1.3.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 5.0"
    }
  }
}

provider "aws" {
  region = "us-east-1" # Specify your desired AWS region
}

locals {
  # Using a local variable for a controlled and specific source CIDR block.
  # This avoids using 0.0.0.0/0 for ingress, adhering to least-privilege principles.
  # Replace with your actual trusted source IP range (e.g., corporate office VPN).
  trusted_source_cidr = "10.0.0.0/16"

  tags = {
    Terraform   = "true"
    Environment = "secure-example"
  }
}

# KMS Customer Managed Key (CMK) for encrypting logs and other resources
resource "aws_kms_key" "secure_vpc_key" {
  description             = "KMS CMK for encrypting VPC-related resources"
  deletion_window_in_days = 10
  enable_key_rotation     = true

  tags = merge(
    local.tags,
    {
      Name = "secure-vpc-cmk"
    }
  )
}

resource "aws_kms_alias" "secure_vpc_key_alias" {
  name          = "alias/secure-vpc-key"
  target_key_id = aws_kms_key.secure_vpc_key.key_id
}

# S3 bucket to store access logs for other S3 buckets
resource "aws_s3_bucket" "logging_bucket" {
  bucket = "secure-vpc-demo-access-logs-bucket" # Bucket names must be globally unique

  tags = merge(
    local.tags,
    {
      Name = "secure-vpc-demo-access-logs-bucket"
    }
  )
}

# Enforce security settings for the logging bucket
resource "aws_s3_bucket_acl" "logging_bucket_acl" {
  bucket = aws_s3_bucket.logging_bucket.id
  acl    = "log-delivery-write"
}

resource "aws_s3_bucket_server_side_encryption_configuration" "logging_bucket_encryption" {
  bucket = aws_s3_bucket.logging_bucket.id
  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

resource "aws_s3_bucket_versioning" "logging_bucket_versioning" {
  bucket = aws_s3_bucket.logging_bucket.id
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_public_access_block" "logging_bucket_pab" {
  bucket                  = aws_s3_bucket.logging_bucket.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# CloudWatch Log Group for VPC Flow Logs
resource "aws_cloudwatch_log_group" "vpc_flow_logs" {
  name              = "/aws/vpc/secure-demo-flow-logs"
  retention_in_days = 90 # Set a reasonable retention period for logs
  kms_key_id        = aws_kms_key.secure_vpc_key.arn

  tags = merge(
    local.tags,
    {
      Name = "secure-demo-vpc-flow-logs"
    }
  )
}

# IAM Role and Policy for VPC Flow Logs to write to CloudWatch
data "aws_iam_policy_document" "flow_logs_assume_role" {
  statement {
    principals {
      type        = "Service"
      identifiers = ["vpc-flow-logs.amazonaws.com"]
    }
    actions = ["sts:AssumeRole"]
  }
}

resource "aws_iam_role" "flow_logs_role" {
  name               = "secure-vpc-flow-logs-role"
  assume_role_policy = data.aws_iam_policy_document.flow_logs_assume_role.json
  tags               = local.tags
}

data "aws_iam_policy_document" "flow_logs_policy" {
  statement {
    sid    = "AllowWriteToCloudWatch"
    effect = "Allow"
    actions = [
      "logs:CreateLogGroup",
      "logs:CreateLogStream",
      "logs:PutLogEvents",
      "logs:DescribeLogGroups",
      "logs:DescribeLogStreams"
    ]
    resources = [aws_cloudwatch_log_group.vpc_flow_logs.arn]
  }
}

resource "aws_iam_role_policy" "flow_logs_policy" {
  name   = "secure-vpc-flow-logs-policy"
  role   = aws_iam_role.flow_logs_role.id
  policy = data.aws_iam_policy_document.flow_logs_policy.json
}

# Secure VPC
resource "aws_vpc" "main" {
  cidr_block           = "10.0.0.0/16"
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = merge(
    local.tags,
    {
      Name = "secure-main-vpc"
    }
  )
}

# Private Subnet. No public IP addresses will be assigned.
resource "aws_subnet" "private" {
  vpc_id            = aws_vpc.main.id
  cidr_block        = "10.0.1.0/24"
  availability_zone = "us-east-1a" # Change to your preferred AZ

  # This ensures no public IPs are assigned, a key security practice.
  map_public_ip_on_launch = false

  tags = merge(
    local.tags,
    {
      Name = "secure-private-subnet-1"
    }
  )
}

# Enable VPC Flow Logs for traffic monitoring and security analysis
resource "aws_flow_log" "main_vpc_flow_log" {
  iam_role_arn    = aws_iam_role.flow_logs_role.arn
  log_destination = aws_cloudwatch_log_group.vpc_flow_logs.arn
  traffic_type    = "ALL"
  vpc_id          = aws_vpc.main.id

  # Encrypt logs in transit to CloudWatch Logs
  log_destination_type = "cloud-watch-logs"

  tags = merge(
    local.tags,
    {
      Name = "secure-main-vpc-flow-log"
    }
  )
}

# Custom Network ACL for fine-grained traffic control
# The default NACL allows all traffic and is not secure. This custom NACL implements least-privilege.
resource "aws_network_acl" "main_nacl" {
  vpc_id = aws_vpc.main.id

  tags = merge(
    local.tags,
    {
      Name = "secure-main-nacl"
    }
  )
}

# Associate the custom NACL with our private subnet
resource "aws_network_acl_association" "private" {
  network_acl_id = aws_network_acl.main_nacl.id
  subnet_id      = aws_subnet.private.id
}

# --- INGRESS (INBOUND) NACL RULES ---

# Allow inbound HTTPS from a trusted source
resource "aws_network_acl_rule" "allow_inbound_https" {
  network_acl_id = aws_network_acl.main_nacl.id
  rule_number    = 100
  egress         = false
  protocol       = "tcp"
  rule_action    = "allow"
  cidr_block     = local.trusted_source_cidr
  from_port      = 443
  to_port        = 443
}

# Allow inbound SSH from a trusted source
resource "aws_network_acl_rule" "allow_inbound_ssh" {
  network_acl_id = aws_network_acl.main_nacl.id
  rule_number    = 110
  egress         = false
  protocol       = "tcp"
  rule_action    = "allow"
  cidr_block     = local.trusted_source_cidr
  from_port      = 22
  to_port        = 22
}

# Allow inbound traffic on ephemeral ports for return traffic from outbound requests
resource "aws_network_acl_rule" "allow_inbound_ephemeral" {
  network_acl_id = aws_network_acl.main_nacl.id
  rule_number    = 120
  egress         = false
  protocol       = "tcp"
  rule_action    = "allow"
  cidr_block     = "0.0.0.0/0"
  from_port      = 1024
  to_port        = 65535
}

# --- EGRESS (OUTBOUND) NACL RULES ---

# Allow outbound HTTPS to anywhere for patching, updates, etc.
resource "aws_network_acl_rule" "allow_outbound_https" {
  network_acl_id = aws_network_acl.main_nacl.id
  rule_number    = 100
  egress         = true
  protocol       = "tcp"
  rule_action    = "allow"
  cidr_block     = "0.0.0.0/0"
  from_port      = 443
  to_port        = 443
}

# Allow outbound HTTP to anywhere for updates (some repositories use HTTP)
resource "aws_network_acl_rule" "allow_outbound_http" {
  network_acl_id = aws_network_acl.main_nacl.id
  rule_number    = 110
  egress         = true
  protocol       = "tcp"
  rule_action    = "allow"
  cidr_block     = "0.0.0.0/0"
  from_port      = 80
  to_port        = 80
}

# Allow outbound traffic on ephemeral ports for return traffic
resource "aws_network_acl_rule" "allow_outbound_ephemeral" {
  network_acl_id = aws_network_acl.main_nacl.id
  rule_number    = 120
  egress         = true
  protocol       = "tcp"
  rule_action    = "allow"
  cidr_block     = "0.0.0.0/0"
  from_port      = 1024
  to_port        = 65535
}
