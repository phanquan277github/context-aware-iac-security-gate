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
  name_prefix = "secure-db-vpc"
  tags = {
    Terraform   = "true"
    Environment = "production"
    Project     = "SecureDatabaseVPC"
  }
}

#------------------------------------------------------------------------------
# KMS Key for Encryption
# A customer-managed key provides more control and is used for encrypting logs.
#------------------------------------------------------------------------------
resource "aws_kms_key" "main" {
  description             = "KMS key for encrypting VPC logs and other resources"
  deletion_window_in_days = 10
  enable_key_rotation     = true
  tags                    = local.tags
}

#------------------------------------------------------------------------------
# CloudWatch Log Group for VPC Flow Logs
# Storing logs centrally and encrypted is crucial for security monitoring.
#------------------------------------------------------------------------------
resource "aws_cloudwatch_log_group" "flow_logs" {
  name              = "/aws/vpc/${local.name_prefix}-flow-logs"
  retention_in_days = 90 # Set a log retention period according to compliance needs
  kms_key_id        = aws_kms_key.main.arn
  tags              = local.tags
}

#------------------------------------------------------------------------------
# Core VPC Networking
#------------------------------------------------------------------------------
resource "aws_vpc" "main" {
  cidr_block           = "10.0.0.0/16"
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = merge(local.tags, {
    Name = "${local.name_prefix}-vpc"
  })
}

# Get available AZs to ensure subnets are in different zones
data "aws_availability_zones" "available" {
  state = "available"
}

# Public Subnets are required for internet-facing resources like NAT Gateways
resource "aws_subnet" "public" {
  count                   = 2
  vpc_id                  = aws_vpc.main.id
  cidr_block              = "10.0.${100 + count.index}.0/24"
  availability_zone       = data.aws_availability_zones.available.names[count.index]
  map_public_ip_on_launch = true # Required for NAT Gateway

  tags = merge(local.tags, {
    Name   = "${local.name_prefix}-public-subnet-${data.aws_availability_zones.available.names[count.index]}"
    Tier   = "Public"
    AZ_Num = count.index + 1
  })
}

# Private Subnets for secure resources like databases
resource "aws_subnet" "private" {
  count             = 2
  vpc_id            = aws_vpc.main.id
  cidr_block        = "10.0.${count.index}.0/24"
  availability_zone = data.aws_availability_zones.available.names[count.index]

  tags = merge(local.tags, {
    Name   = "${local.name_prefix}-private-subnet-${data.aws_availability_zones.available.names[count.index]}"
    Tier   = "Private"
    AZ_Num = count.index + 1
  })
}

resource "aws_internet_gateway" "main" {
  vpc_id = aws_vpc.main.id

  tags = merge(local.tags, {
    Name = "${local.name_prefix}-igw"
  })
}

# Elastic IP is required for the NAT Gateway
resource "aws_eip" "nat" {
  domain = "vpc"
  tags = merge(local.tags, {
    Name = "${local.name_prefix}-nat-eip"
  })
}

# NAT Gateway allows private subnets to access the internet for updates/patches
resource "aws_nat_gateway" "main" {
  allocation_id = aws_eip.nat.id
  subnet_id     = aws_subnet.public[0].id

  tags = merge(local.tags, {
    Name = "${local.name_prefix}-nat-gw"
  })

  depends_on = [aws_internet_gateway.main]
}

resource "aws_route_table" "public" {
  vpc_id = aws_vpc.main.id

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.main.id
  }

  tags = merge(local.tags, {
    Name = "${local.name_prefix}-public-rt"
  })
}

resource "aws_route_table" "private" {
  vpc_id = aws_vpc.main.id

  route {
    cidr_block     = "0.0.0.0/0"
    nat_gateway_id = aws_nat_gateway.main.id
  }

  tags = merge(local.tags, {
    Name = "${local.name_prefix}-private-rt"
  })
}

resource "aws_route_table_association" "public" {
  count          = 2
  subnet_id      = aws_subnet.public[count.index].id
  route_table_id = aws_route_table.public.id
}

resource "aws_route_table_association" "private" {
  count          = 2
  subnet_id      = aws_subnet.private[count.index].id
  route_table_id = aws_route_table.private.id
}

#------------------------------------------------------------------------------
# Logging and Monitoring
# VPC Flow Logs capture information about IP traffic going to and from network interfaces.
#------------------------------------------------------------------------------
resource "aws_iam_role" "flow_logs" {
  name = "${local.name_prefix}-flow-logs-role"
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = "sts:AssumeRole"
        Effect = "Allow"
        Principal = {
          Service = "vpc-flow-logs.amazonaws.com"
        }
      },
    ]
  })
  tags = local.tags
}

resource "aws_iam_role_policy" "flow_logs" {
  name = "${local.name_prefix}-flow-logs-policy"
  role = aws_iam_role.flow_logs.id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = [
          "logs:CreateLogStream",
          "logs:PutLogEvents",
          "logs:DescribeLogGroups",
          "logs:DescribeLogStreams"
        ]
        Effect   = "Allow"
        Resource = aws_cloudwatch_log_group.flow_logs.arn
      },
    ]
  })
}

resource "aws_flow_log" "main" {
  iam_role_arn         = aws_iam_role.flow_logs.arn
  log_destination      = aws_cloudwatch_log_group.flow_logs.arn
  log_destination_type = "cloud-watch-logs"
  traffic_type         = "ALL"
  vpc_id               = aws_vpc.main.id

  tags = merge(local.tags, {
    Name = "${local.name_prefix}-flow-log"
  })
}

#------------------------------------------------------------------------------
# Security Group & DB Subnet Group
#------------------------------------------------------------------------------
resource "aws_security_group" "database_access" {
  name        = "${local.name_prefix}-db-sg"
  description = "Controls access to MySQL and PostgreSQL databases"
  vpc_id      = aws_vpc.main.id

  # Egress is allowed to anywhere for patches and updates via the NAT Gateway.
  # This can be restricted further if needed.
  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  # SECURITY OVERRIDE: Allowing inbound traffic from 0.0.0.0/0 is highly insecure.
  # The rule has been removed. Add specific, trusted IP ranges for bastion hosts
  # or application servers instead. Example ingress block is commented out below.
  /*
  ingress {
    description     = "Allow MySQL from trusted source"
    from_port       = 3306
    to_port         = 3306
    protocol        = "tcp"
    cidr_blocks     = ["10.0.0.0/16"] # CHANGEME: Replace with your App Security Group ID or a trusted CIDR
  }
  ingress {
    description     = "Allow PostgreSQL from trusted source"
    from_port       = 5432
    to_port         = 5432
    protocol        = "tcp"
    cidr_blocks     = ["10.0.0.0/16"] # CHANGEME: Replace with your App Security Group ID or a trusted CIDR
  }
  */

  tags = merge(local.tags, {
    Name = "${local.name_prefix}-db-sg"
  })
}

# A DB Subnet group should only contain private subnets for security.
resource "aws_db_subnet_group" "main" {
  name       = "${local.name_prefix}-subnet-group"
  subnet_ids = aws_subnet.private[*].id

  tags = merge(local.tags, {
    Name = "${local.name_prefix}-db-subnet-group"
  })
}
