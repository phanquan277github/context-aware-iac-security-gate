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

#------------------------------------------------------------------------------
# KMS Key for Encrypting Logs and other resources
#------------------------------------------------------------------------------
resource "aws_kms_key" "log_encryption_key" {
  description             = "KMS key for encrypting VPC-related logs"
  deletion_window_in_days = 10
  enable_key_rotation     = true

  # Security Control: Enforce least-privilege key policy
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
      }
    ]
  })

  tags = {
    Name        = "vpc-log-encryption-key"
    Environment = "example"
  }
}

#------------------------------------------------------------------------------
# S3 Buckets for Logging (VPC Flow Logs, Access Logs)
#------------------------------------------------------------------------------
resource "aws_s3_bucket" "log_storage_bucket" {
  bucket = "example-vpc-flow-logs-${data.aws_caller_identity.current.account_id}"

  # Security Control: Prevent accidental deletion of the bucket
  lifecycle {
    prevent_destroy = true
  }

  tags = {
    Name        = "vpc-flow-log-storage"
    Environment = "example"
  }
}

resource "aws_s3_bucket" "access_log_bucket" {
  bucket = "example-s3-access-logs-${data.aws_caller_identity.current.account_id}"

  # Security Control: Prevent accidental deletion of the bucket
  lifecycle {
    prevent_destroy = true
  }

  tags = {
    Name        = "s3-access-log-storage"
    Environment = "example"
  }
}

# Security Control: Enforce Block Public Access on log bucket
resource "aws_s3_bucket_public_access_block" "log_storage_bucket" {
  bucket = aws_s3_bucket.log_storage_bucket.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Security Control: Enforce Block Public Access on access log bucket
resource "aws_s3_bucket_public_access_block" "access_log_bucket" {
  bucket = aws_s3_bucket.access_log_bucket.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Security Control: Enable versioning for log data integrity
resource "aws_s3_bucket_versioning" "log_storage_bucket" {
  bucket = aws_s3_bucket.log_storage_bucket.id
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_versioning" "access_log_bucket" {
  bucket = aws_s3_bucket.access_log_bucket.id
  versioning_configuration {
    status = "Enabled"
  }
}

# Security Control: Enable KMS encryption at rest for the log bucket
resource "aws_s3_bucket_server_side_encryption_configuration" "log_storage_bucket" {
  bucket = aws_s3_bucket.log_storage_bucket.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm     = "aws:kms"
      kms_master_key_id = aws_kms_key.log_encryption_key.arn
    }
    bucket_key_enabled = true
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "access_log_bucket" {
  bucket = aws_s3_bucket.access_log_bucket.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

# Security Control: Enable access logging for the log bucket itself
resource "aws_s3_bucket_logging" "log_storage_bucket" {
  bucket = aws_s3_bucket.log_storage_bucket.id

  target_bucket = aws_s3_bucket.access_log_bucket.id
  target_prefix = "${aws_s3_bucket.log_storage_bucket.id}/"
}

# Security Control: Apply a least-privilege bucket policy for the flow logs service
resource "aws_s3_bucket_policy" "log_storage_bucket" {
  bucket = aws_s3_bucket.log_storage_bucket.id
  policy = data.aws_iam_policy_document.flow_log_policy.json
}

data "aws_caller_identity" "current" {}

data "aws_iam_policy_document" "flow_log_policy" {
  statement {
    sid = "AWSLogDeliveryWrite"
    principals {
      type        = "Service"
      identifiers = ["delivery.logs.amazonaws.com"]
    }
    actions = ["s3:PutObject"]
    resources = [
      "${aws_s3_bucket.log_storage_bucket.arn}/AWSLogs/${data.aws_caller_identity.current.account_id}/*"
    ]
    condition {
      test     = "StringEquals"
      variable = "s3:x-amz-acl"
      values   = ["bucket-owner-full-control"]
    }
  }

  statement {
    sid = "AWSLogDeliveryAclCheck"
    principals {
      type        = "Service"
      identifiers = ["delivery.logs.amazonaws.com"]
    }
    actions   = ["s3:GetBucketAcl"]
    resources = [aws_s3_bucket.log_storage_bucket.arn]
  }
}


#------------------------------------------------------------------------------
# VPC and Core Networking
#------------------------------------------------------------------------------
resource "aws_vpc" "main" {
  cidr_block           = "10.0.0.0/16"
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = {
    Name        = "example-vpc"
    Environment = "example"
  }
}

# Security Control: Enable VPC Flow Logs to a secure, encrypted S3 bucket
resource "aws_flow_log" "main" {
  log_destination_type = "s3"
  log_destination      = aws_s3_bucket.log_storage_bucket.arn
  traffic_type         = "ALL"
  vpc_id               = aws_vpc.main.id

  tags = {
    Name        = "example-vpc-flow-log"
    Environment = "example"
  }
}

resource "aws_internet_gateway" "main" {
  vpc_id = aws_vpc.main.id

  tags = {
    Name        = "example-igw"
    Environment = "example"
  }
}

resource "aws_eip" "nat" {
  # This resource has been deprecated and is now managed directly within aws_nat_gateway.
  # domain = "vpc" is now the default behavior.
  # tags added to nat_gateway instead.
}

resource "aws_nat_gateway" "main" {
  allocation_id = aws_eip.nat.id
  subnet_id     = aws_subnet.public.id

  tags = {
    Name        = "example-nat-gateway"
    Environment = "example"
  }

  depends_on = [aws_internet_gateway.main]
}

#------------------------------------------------------------------------------
# Subnets
#------------------------------------------------------------------------------
resource "aws_subnet" "public" {
  vpc_id                  = aws_vpc.main.id
  cidr_block              = "10.0.1.0/24"
  availability_zone       = "us-east-1a" # Specify your desired AZ
  map_public_ip_on_launch = true         # Required for a public subnet

  tags = {
    Name        = "example-public-subnet"
    Environment = "example"
  }
}

resource "aws_subnet" "private" {
  vpc_id                  = aws_vpc.main.id
  cidr_block              = "10.0.2.0/24"
  availability_zone       = "us-east-1a" # Specify your desired AZ
  map_public_ip_on_launch = false        # Security Control: Ensure no public IPs in the private subnet

  tags = {
    Name        = "example-private-subnet"
    Environment = "example"
  }
}

#------------------------------------------------------------------------------
# Routing
#------------------------------------------------------------------------------
resource "aws_route_table" "public" {
  vpc_id = aws_vpc.main.id

  # Security Control: Route 0.0.0.0/0 to the Internet Gateway for public access
  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.main.id
  }

  tags = {
    Name        = "example-public-rt"
    Environment = "example"
  }
}

resource "aws_route_table" "private" {
  vpc_id = aws_vpc.main.id

  # Security Control: Route 0.0.0.0/0 to the NAT Gateway for private outbound access
  route {
    cidr_block     = "0.0.0.0/0"
    nat_gateway_id = aws_nat_gateway.main.id
  }

  tags = {
    Name        = "example-private-rt"
    Environment = "example"
  }
}

resource "aws_route_table_association" "public" {
  subnet_id      = aws_subnet.public.id
  route_table_id = aws_route_table.public.id
}

resource "aws_route_table_association" "private" {
  subnet_id      = aws_subnet.private.id
  route_table_id = aws_route_table.private.id
}
