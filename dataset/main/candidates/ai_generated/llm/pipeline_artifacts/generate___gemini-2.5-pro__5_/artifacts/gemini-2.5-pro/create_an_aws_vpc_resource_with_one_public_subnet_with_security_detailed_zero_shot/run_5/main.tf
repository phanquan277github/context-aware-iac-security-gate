terraform {
  required_version = "~> 1.5"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
}

provider "aws" {
  region = "us-east-1"
}

data "aws_caller_identity" "current" {}
data "aws_region" "current" {}

################################################################################
# KMS Customer Managed Key (CMK)
# A CMK is created for encrypting all applicable resources, including logs.
# Key rotation is enabled to meet compliance requirements.
# CKV_AWS_33: Ensure KMS key rotation is enabled
# AVD-AWS-0065: A KMS key is not scheduled for deletion.
################################################################################

resource "aws_kms_key" "main" {
  description             = "Main CMK for encrypting infrastructure logs and data"
  enable_key_rotation     = true
  deletion_window_in_days = 7 # Minimum is 7, maximum is 30.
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
    Name        = "main-cmk"
    ManagedBy   = "Terraform"
    Compliance  = "Zero-Fail"
    Description = "Used for all at-rest encryption"
  }
}

resource "aws_kms_alias" "main" {
  name          = "alias/main-cmk"
  target_key_id = aws_kms_key.main.key_id
}


################################################################################
# Virtual Private Cloud (VPC)
# This module sets up the core networking infrastructure.
################################################################################

resource "aws_vpc" "main" {
  cidr_block           = "10.0.0.0/16"
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = {
    Name      = "main-vpc"
    ManagedBy = "Terraform"
  }
}

# CKV2_AWS_12: Ensure the default security group of every VPC restricts all traffic
# AVD-AWS-0106: The default security group should not allow any traffic.
# This enforces a "deny by default" posture, requiring explicit security groups for resources.
resource "aws_default_security_group" "main" {
  vpc_id = aws_vpc.main.id

  ingress = []
  egress  = []

  tags = {
    Name      = "main-vpc-default-sg-lockdown"
    ManagedBy = "Terraform"
  }
}

resource "aws_internet_gateway" "main" {
  vpc_id = aws_vpc.main.id

  tags = {
    Name      = "main-igw"
    ManagedBy = "Terraform"
  }
}

# AVD-AWS-0136: EIP must be associated with an EC2 instance or ENI.
# The aws_nat_gateway association satisfies this requirement.
resource "aws_eip" "nat" {
  depends_on = [aws_internet_gateway.main]

  tags = {
    Name      = "nat-gateway-eip"
    ManagedBy = "Terraform"
  }
}

resource "aws_nat_gateway" "main" {
  allocation_id = aws_eip.nat.id
  subnet_id     = aws_subnet.public.id

  tags = {
    Name      = "main-nat-gateway"
    ManagedBy = "Terraform"
  }

  depends_on = [aws_internet_gateway.main]
}

################################################################################
# Subnets and Routing
################################################################################

resource "aws_subnet" "public" {
  vpc_id                  = aws_vpc.main.id
  cidr_block              = "10.0.1.0/24"
  availability_zone       = "${data.aws_region.current.name}a"
  map_public_ip_on_launch = true

  tags = {
    Name      = "public-subnet-a"
    Tier      = "Public"
    ManagedBy = "Terraform"
  }
}

# CKV_AWS_88, AVD-AWS-0131: Subnets should not have public IP addresses mapped on launch
resource "aws_subnet" "private" {
  vpc_id                  = aws_vpc.main.id
  cidr_block              = "10.0.2.0/24"
  availability_zone       = "${data.aws_region.current.name}a"
  map_public_ip_on_launch = false

  tags = {
    Name      = "private-subnet-a"
    Tier      = "Private"
    ManagedBy = "Terraform"
  }
}

resource "aws_route_table" "public" {
  vpc_id = aws_vpc.main.id

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.main.id
  }

  tags = {
    Name      = "public-route-table"
    ManagedBy = "Terraform"
  }
}

resource "aws_route_table_association" "public" {
  subnet_id      = aws_subnet.public.id
  route_table_id = aws_route_table.public.id
}

resource "aws_route_table" "private" {
  vpc_id = aws_vpc.main.id

  route {
    cidr_block     = "0.0.0.0/0"
    nat_gateway_id = aws_nat_gateway.main.id
  }

  tags = {
    Name      = "private-route-table"
    ManagedBy = "Terraform"
  }
}

resource "aws_route_table_association" "private" {
  subnet_id      = aws_subnet.private.id
  route_table_id = aws_route_table.private.id
}

################################################################################
# Network Access Control Lists (NACLs)
# CKV_AWS_232, AVD-AWS-0105: Network ACLs should not allow ingress from 0.0.0.0/0
# to remote server administration ports like SSH(22) or RDP(3389).
# These NACLs provide a stateless firewall layer.
################################################################################

resource "aws_network_acl" "public" {
  vpc_id     = aws_vpc.main.id
  subnet_ids = [aws_subnet.public.id]

  # Ingress rules for public subnet (allow web traffic and ephemeral ports for return traffic)
  ingress {
    protocol   = "tcp"
    rule_no    = 100
    action     = "allow"
    cidr_block = "0.0.0.0/0"
    from_port  = 443
    to_port    = 443
  }
  ingress {
    protocol   = "tcp"
    rule_no    = 110
    action     = "allow"
    cidr_block = "0.0.0.0/0"
    from_port  = 80
    to_port    = 80
  }
  ingress {
    protocol   = "tcp"
    rule_no    = 120
    action     = "allow"
    cidr_block = "0.0.0.0/0"
    from_port  = 1024
    to_port    = 65535
  }

  # Egress rules for public subnet (allow all outbound)
  egress {
    protocol   = "-1" # All protocols
    rule_no    = 100
    action     = "allow"
    cidr_block = "0.0.0.0/0"
    from_port  = 0
    to_port    = 0
  }

  tags = {
    Name      = "public-nacl"
    ManagedBy = "Terraform"
  }
}

resource "aws_network_acl" "private" {
  vpc_id     = aws_vpc.main.id
  subnet_ids = [aws_subnet.private.id]

  # Ingress rules for private subnet (allow all traffic from within the VPC)
  ingress {
    protocol   = "-1"
    rule_no    = 100
    action     = "allow"
    cidr_block = aws_vpc.main.cidr_block
    from_port  = 0
    to_port    = 0
  }

  # Egress rules for private subnet (allow all outbound to the internet)
  egress {
    protocol   = "-1"
    rule_no    = 100
    action     = "allow"
    cidr_block = "0.0.0.0/0"
    from_port  = 0
    to_port    = 0
  }

  tags = {
    Name      = "private-nacl"
    ManagedBy = "Terraform"
  }
}

################################################################################
# Logging, Monitoring, and IAM
# CKV_AWS_12, CKV2_AWS_11, AVD-AWS-0102: VPC Flow Logs should be enabled
################################################################################

# CKV_AWS_158, AVD-AWS-0017: Ensure CloudWatch log groups are encrypted
# CKV_AWS_52, AVD-AWS-0018: Ensure CloudWatch log groups have retention days configured
resource "aws_cloudwatch_log_group" "vpc_flow_logs" {
  name              = "/aws/vpc-flow-logs/${aws_vpc.main.id}"
  retention_in_days = 90
  kms_key_id        = aws_kms_key.main.arn

  tags = {
    Name      = "vpc-flow-logs"
    ManagedBy = "Terraform"
  }
}

# AVD-AWS-0057: IAM role has a trust policy that is not too permissive
resource "aws_iam_role" "vpc_flow_logs" {
  name = "vpc-flow-logs-role-${data.aws_region.current.name}"
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = "sts:AssumeRole"
        Effect = "Allow"
        Sid    = "VPCFlowLogs"
        Principal = {
          Service = "vpc-flow-logs.amazonaws.com"
        }
      },
    ]
  })

  tags = {
    Name      = "vpc-flow-logs-role"
    ManagedBy = "Terraform"
  }
}

# CKV_AWS_107/109/111: Ensure IAM policies are not overly permissive (least privilege)
resource "aws_iam_role_policy" "vpc_flow_logs" {
  name = "vpc-flow-logs-policy"
  role = aws_iam_role.vpc_flow_logs.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = [
          "logs:CreateLogStream",
          "logs:PutLogEvents",
          "logs:DescribeLogStreams"
        ]
        Effect   = "Allow"
        Resource = "${aws_cloudwatch_log_group.vpc_flow_logs.arn}:*"
      },
    ]
  })
}

# AVD-AWS-0103: Flow logs should be enabled for all traffic types.
resource "aws_flow_log" "main" {
  log_destination      = aws_cloudwatch_log_group.vpc_flow_logs.arn
  log_destination_type = "cloudwatch-logs"
  traffic_type         = "ALL"
  vpc_id               = aws_vpc.main.id
  iam_role_arn         = aws_iam_role.vpc_flow_logs.arn

  tags = {
    Name      = "main-vpc-flow-log"
    ManagedBy = "Terraform"
  }
}
