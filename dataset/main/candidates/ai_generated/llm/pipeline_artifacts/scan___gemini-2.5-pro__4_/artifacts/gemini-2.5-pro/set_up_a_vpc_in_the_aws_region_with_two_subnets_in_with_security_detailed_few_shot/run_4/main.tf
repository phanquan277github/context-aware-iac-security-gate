terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 5.0"
    }
  }
}

provider "aws" {
  region = "us-east-1"
}

data "aws_caller_identity" "current" {}
data "aws_region" "current" {}
data "aws_availability_zones" "available" {
  state = "available"
}

# CKV_AWS_66, AVD-AWS-0109: VPC Flow Logs require a KMS key and CloudWatch Log Group
# CKV_AWS_7, AVD-AWS-0039: KMS Key rotation must be enabled
# CKV_AWS_33, AVD-AWS-0065: KMS Key policy must not have wildcard principals
resource "aws_kms_key" "flow_logs_key" {
  description             = "KMS key for encrypting VPC flow logs"
  deletion_window_in_days = 10
  enable_key_rotation     = true

  policy = jsonencode({
    Version = "2012-10-17",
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
        Sid    = "Allow CloudWatch Logs to use the key",
        Effect = "Allow",
        Principal = {
          Service = "logs.${data.aws_region.current.name}.amazonaws.com"
        },
        Action = [
          "kms:Encrypt*",
          "kms:Decrypt*",
          "kms:ReEncrypt*",
          "kms:GenerateDataKey*",
          "kms:Describe*"
        ],
        Resource = "*",
        Condition = {
          ArnEquals = {
            "kms:EncryptionContext:aws:logs:arn" = "arn:aws:logs:${data.aws_region.current.name}:${data.aws_caller_identity.current.account_id}:log-group:*"
          }
        }
      }
    ]
  })

  tags = {
    Name = "flow-logs-encryption-key"
  }
}

# CKV_AWS_84, AVD-AWS-0017: CloudWatch log groups must have a retention policy
# CKV_AWS_158: CloudWatch log groups must be encrypted with a KMS CMK
resource "aws_cloudwatch_log_group" "flow_logs_group" {
  name              = "vpc-flow-logs"
  retention_in_days = 30
  kms_key_id        = aws_kms_key.flow_logs_key.arn

  tags = {
    Name = "vpc-flow-logs-group"
  }
}

# CKV_AWS_290, CKV_AWS_355: IAM policies must use specific ARNs, not "*" in resources
resource "aws_iam_policy" "flow_logs_policy" {
  name        = "vpc-flow-logs-policy"
  description = "IAM policy for VPC Flow Logs to CloudWatch"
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
        Resource = aws_cloudwatch_log_group.flow_logs_group.arn
      }
    ]
  })
}

resource "aws_iam_role" "flow_logs_role" {
  name               = "vpc-flow-logs-role"
  assume_role_policy = jsonencode({
    Version = "2012-10-17",
    Statement = [
      {
        Effect = "Allow",
        Principal = {
          Service = "vpc-flow-logs.amazonaws.com"
        },
        Action = "sts:AssumeRole"
      }
    ]
  })
}

resource "aws_iam_role_policy_attachment" "flow_logs_attachment" {
  role       = aws_iam_role.flow_logs_role.name
  policy_arn = aws_iam_policy.flow_logs_policy.arn
}

# CKV2_AWS_21: VPCs should have DNS hostnames enabled
resource "aws_vpc" "main" {
  cidr_block           = "10.0.0.0/16"
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = {
    Name = "secure-main-vpc"
  }
}

# CKV_AWS_66, AVD-AWS-0109: VPC Flow Logs must be enabled
resource "aws_flow_log" "main_vpc_flow_logs" {
  iam_role_arn         = aws_iam_role.flow_logs_role.arn
  log_destination      = aws_cloudwatch_log_group.flow_logs_group.arn
  log_destination_type = "cloud-watch-logs"
  traffic_type         = "ALL"
  vpc_id               = aws_vpc.main.id

  depends_on = [aws_iam_role_policy_attachment.flow_logs_attachment]
}

resource "aws_internet_gateway" "main_igw" {
  vpc_id = aws_vpc.main.id

  tags = {
    Name = "main-igw"
  }
}

resource "aws_route_table" "public_rt" {
  vpc_id = aws_vpc.main.id

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.main_igw.id
  }

  tags = {
    Name = "public-route-table"
  }
}

# CKV_AWS_130, AVD-AWS-0164: Subnets should not have map_public_ip_on_launch enabled
resource "aws_subnet" "public_a" {
  vpc_id                  = aws_vpc.main.id
  cidr_block              = "10.0.1.0/24"
  availability_zone       = data.aws_availability_zones.available.names[0]
  map_public_ip_on_launch = false

  tags = {
    Name = "public-subnet-a"
  }
}

resource "aws_subnet" "public_b" {
  vpc_id                  = aws_vpc.main.id
  cidr_block              = "10.0.2.0/24"
  availability_zone       = data.aws_availability_zones.available.names[1]
  map_public_ip_on_launch = false

  tags = {
    Name = "public-subnet-b"
  }
}

resource "aws_route_table_association" "public_a_assoc" {
  subnet_id      = aws_subnet.public_a.id
  route_table_id = aws_route_table.public_rt.id
}

resource "aws_route_table_association" "public_b_assoc" {
  subnet_id      = aws_subnet.public_b.id
  route_table_id = aws_route_table.public_rt.id
}

# CKV2_AWS_1, CKV_AWS_262: Network ACLs must not allow ingress from 0.0.0.0/0 on sensitive ports
resource "aws_network_acl" "main_nacl" {
  vpc_id     = aws_vpc.main.id
  subnet_ids = [aws_subnet.public_a.id, aws_subnet.public_b.id]

  # Allow inbound HTTP/HTTPS traffic
  ingress {
    protocol   = "tcp"
    rule_no    = 100
    action     = "allow"
    cidr_block = "0.0.0.0/0"
    from_port  = 80
    to_port    = 80
  }
  ingress {
    protocol   = "tcp"
    rule_no    = 110
    action     = "allow"
    cidr_block = "0.0.0.0/0"
    from_port  = 443
    to_port    = 443
  }
  # Allow inbound return traffic on ephemeral ports
  ingress {
    protocol   = "tcp"
    rule_no    = 120
    action     = "allow"
    cidr_block = "0.0.0.0/0"
    from_port  = 1024
    to_port    = 65535
  }
  # Explicitly deny inbound SSH from the internet
  ingress {
    protocol   = "tcp"
    rule_no    = 200
    action     = "deny"
    cidr_block = "0.0.0.0/0"
    from_port  = 22
    to_port    = 22
  }

  # Allow all outbound traffic
  egress {
    protocol   = "-1"
    rule_no    = 100
    action     = "allow"
    cidr_block = "0.0.0.0/0"
    from_port  = 0
    to_port    = 0
  }

  tags = {
    Name = "main-secure-nacl"
  }
}

# CKV_AWS_23, CKV_AWS_260, CKV2_AWS_5: Security Groups must have descriptions and not allow unrestricted access
# As per security requirements, ingress rules for MySQL (3306) and PostgreSQL (5432) from any IP (0.0.0.0/0)
# are explicitly forbidden. A secure rule with a specific source IP/SG must be added by the user.
resource "aws_security_group" "database_sg" {
  name        = "database-access-security-group"
  description = "Security group for database access. Ingress rules must be added with specific, trusted source IPs."
  vpc_id      = aws_vpc.main.id

  egress {
    description      = "Allow all outbound traffic"
    from_port        = 0
    to_port          = 0
    protocol         = "-1"
    cidr_blocks      = ["0.0.0.0/0"]
    ipv6_cidr_blocks = ["::/0"]
  }

  tags = {
    Name = "database-access-sg"
  }
}

# CKV2_AWS_12, AVD-AWS-0178: Default security group should not have any rules to enforce a deny-all default posture
resource "aws_default_security_group" "default" {
  vpc_id = aws_vpc.main.id
  ingress = []
  egress  = []

  tags = {
    Name = "default-sg-locked"
  }
}

resource "aws_db_subnet_group" "database_subnet_group" {
  name       = "database-subnet-group"
  subnet_ids = [aws_subnet.public_a.id, aws_subnet.public_b.id]

  tags = {
    Name = "database-subnet-group"
  }
}
