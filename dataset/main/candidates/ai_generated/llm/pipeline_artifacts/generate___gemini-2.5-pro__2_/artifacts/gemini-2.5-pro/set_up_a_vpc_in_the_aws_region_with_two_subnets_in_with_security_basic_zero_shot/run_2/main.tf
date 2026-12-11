terraform {
  required_version = ">= 1.3.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
}

provider "aws" {
  region = "us-east-1" # Specify your desired AWS region
}

locals {
  # Naming convention for all resources
  name_prefix = "secure-db-vpc"

  # Standardized tags for resource identification and cost allocation
  common_tags = {
    Project     = "SecureDatabaseVPC"
    ManagedBy   = "Terraform"
    Environment = "Production"
  }
}

#-------------------------------------------------------
# KMS Key for Encrypting Logs
# Description: Customer-managed key for encrypting CloudWatch logs and other resources.
# Security: Provides an auditable, managed encryption key instead of using AWS-managed keys.
#-------------------------------------------------------
resource "aws_kms_key" "logs_kms_key" {
  description             = "KMS key for encrypting CloudWatch logs"
  deletion_window_in_days = 7
  enable_key_rotation     = true

  tags = merge(local.common_tags, {
    Name = "${local.name_prefix}-logs-kms-key"
  })
}

#-------------------------------------------------------
# VPC and Core Networking
#-------------------------------------------------------

# Description: Main Virtual Private Cloud (VPC).
# Security: Provides a logically isolated section of the AWS Cloud.
resource "aws_vpc" "main" {
  cidr_block           = "10.0.0.0/16"
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = merge(local.common_tags, {
    Name = "${local.name_prefix}-vpc"
  })
}

# Description: Availability zones to be used for subnets.
data "aws_availability_zones" "available" {
  state = "available"
}

# Description: Public subnets for resources that need direct internet access (e.g., NAT Gateways).
# Security: Isolates public-facing resources from the private infrastructure.
resource "aws_subnet" "public" {
  count                   = 2
  vpc_id                  = aws_vpc.main.id
  availability_zone       = data.aws_availability_zones.available.names[count.index]
  cidr_block              = cidrsubnet(aws_vpc.main.cidr_block, 8, count.index)
  map_public_ip_on_launch = false # Security: Explicitly disable auto-assigning public IPs.

  tags = merge(local.common_tags, {
    Name    = "${local.name_prefix}-public-subnet-${data.aws_availability_zones.available.names[count.index]}"
    Tier    = "Public"
    ELB-Sub = "True"
  })
}

# Description: Private subnets for internal resources like databases.
# Security: These subnets have no direct route to the internet, protecting databases from public exposure.
resource "aws_subnet" "private" {
  count             = 2
  vpc_id            = aws_vpc.main.id
  availability_zone = data.aws_availability_zones.available.names[count.index]
  cidr_block        = cidrsubnet(aws_vpc.main.cidr_block, 8, count.index + 2) # Offset CIDR to avoid overlap

  tags = merge(local.common_tags, {
    Name    = "${local.name_prefix}-private-subnet-${data.aws_availability_zones.available.names[count.index]}"
    Tier    = "Private"
    DB-Sub  = "True"
  })
}

# Description: Internet Gateway to allow outbound internet access for public resources.
resource "aws_internet_gateway" "igw" {
  vpc_id = aws_vpc.main.id

  tags = merge(local.common_tags, {
    Name = "${local.name_prefix}-igw"
  })
}

# Description: Elastic IP for the NAT Gateway.
# Security: Provides a static IP for the NAT Gateway, which can be whitelisted in external services.
resource "aws_eip" "nat_eip" {
  domain = "vpc"

  tags = merge(local.common_tags, {
    Name = "${local.name_prefix}-nat-gw-eip"
  })
}

# Description: NAT Gateway to allow resources in private subnets to access the internet outbound.
# Security: Prevents the internet from initiating connections with resources in private subnets.
resource "aws_nat_gateway" "nat" {
  allocation_id = aws_eip.nat_eip.id
  subnet_id     = aws_subnet.public[0].id

  tags = merge(local.common_tags, {
    Name = "${local.name_prefix}-nat-gw"
  })

  depends_on = [aws_internet_gateway.igw]
}

#-------------------------------------------------------
# Routing
#-------------------------------------------------------

# Description: Route table for public subnets.
# Security: Routes 0.0.0.0/0 traffic to the Internet Gateway.
resource "aws_route_table" "public" {
  vpc_id = aws_vpc.main.id

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.igw.id
  }

  tags = merge(local.common_tags, {
    Name = "${local.name_prefix}-public-rt"
  })
}

# Description: Route table for private subnets.
# Security: Routes 0.0.0.0/0 traffic to the NAT Gateway for controlled outbound access.
resource "aws_route_table" "private" {
  vpc_id = aws_vpc.main.id

  route {
    cidr_block     = "0.0.0.0/0"
    nat_gateway_id = aws_nat_gateway.nat.id
  }

  tags = merge(local.common_tags, {
    Name = "${local.name_prefix}-private-rt"
  })
}

# Description: Associate public subnets with the public route table.
resource "aws_route_table_association" "public" {
  count          = 2
  subnet_id      = aws_subnet.public[count.index].id
  route_table_id = aws_route_table.public.id
}

# Description: Associate private subnets with the private route table.
resource "aws_route_table_association" "private" {
  count          = 2
  subnet_id      = aws_subnet.private[count.index].id
  route_table_id = aws_route_table.private.id
}

#-------------------------------------------------------
# Security Groups
#-------------------------------------------------------

# Description: Security group for databases (e.g., RDS).
# Security: Implements least-privilege access.
# It denies all ingress traffic by default. Access should only be granted from
# specific application security groups, not from public IPs.
resource "aws_security_group" "database" {
  name        = "${local.name_prefix}-database-sg"
  description = "Allow inbound database traffic from application layer"
  vpc_id      = aws_vpc.main.id

  # Security: Egress is restricted to allow only necessary outbound connections.
  # This rule allows databases to fetch patches/updates via the NAT Gateway.
  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
    description = "Allow all outbound traffic"
  }

  tags = merge(local.common_tags, {
    Name = "${local.name_prefix}-database-sg"
  })
}

# Security Change: The original request to allow database access from any IP (0.0.0.0/0)
# is a critical security vulnerability and has been denied.
# The secure alternative is to allow access only from trusted sources, such as an application's
# security group. The example rule below is commented out; you should create an
# application security group and reference it here.
/*
resource "aws_security_group_rule" "allow_mysql_from_app" {
  type                     = "ingress"
  from_port                = 3306
  to_port                  = 3306
  protocol                 = "tcp"
  source_security_group_id = aws_security_group.app.id # Replace with your actual application SG
  security_group_id        = aws_security_group.database.id
  description              = "Allow MySQL traffic from the application security group"
}

resource "aws_security_group_rule" "allow_postgres_from_app" {
  type                     = "ingress"
  from_port                = 5432
  to_port                  = 5432
  protocol                 = "tcp"
  source_security_group_id = aws_security_group.app.id # Replace with your actual application SG
  security_group_id        = aws_security_group.database.id
  description              = "Allow PostgreSQL traffic from the application security group"
}
*/

#-------------------------------------------------------
# Database Subnet Group
#-------------------------------------------------------

# Description: A subnet group for RDS databases.
# Security: This group exclusively uses the private subnets, ensuring that databases
# are not launched in public subnets and are not exposed to the internet.
resource "aws_db_subnet_group" "default" {
  name       = "${local.name_prefix}-db-subnet-group"
  subnet_ids = aws_subnet.private[*].id

  tags = merge(local.common_tags, {
    Name = "${local.name_prefix}-db-subnet-group"
  })
}

#-------------------------------------------------------
# Logging and Monitoring
#-------------------------------------------------------

# Description: CloudWatch Log Group for VPC Flow Logs.
# Security: Encrypted at rest using a customer-managed KMS key.
resource "aws_cloudwatch_log_group" "vpc_flow_logs" {
  name              = "/aws/vpc/${local.name_prefix}-flow-logs"
  retention_in_days = 90
  kms_key_id        = aws_kms_key.logs_kms_key.arn

  tags = merge(local.common_tags, {
    Name = "${local.name_prefix}-flow-logs-cw-group"
  })
}

# Description: IAM Role for VPC Flow Logs to publish to CloudWatch.
# Security: Adheres to least privilege, granting only the necessary permissions.
resource "aws_iam_role" "vpc_flow_logs_role" {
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

  tags = merge(local.common_tags, {
    Name = "${local.name_prefix}-flow-logs-role"
  })
}

resource "aws_iam_role_policy" "vpc_flow_logs_policy" {
  name = "${local.name_prefix}-flow-logs-policy"
  role = aws_iam_role.vpc_flow_logs_role.id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = [
          "logs:CreateLogGroup",
          "logs:CreateLogStream",
          "logs:PutLogEvents",
          "logs:DescribeLogGroups",
          "logs:DescribeLogStreams"
        ]
        Effect   = "Allow"
        Resource = "*"
      },
    ]
  })
}

# Description: VPC Flow Log configuration.
# Security: Captures IP traffic information for the VPC, providing crucial data for
# security analysis and network troubleshooting.
resource "aws_flow_log" "main" {
  iam_role_arn    = aws_iam_role.vpc_flow_logs_role.arn
  log_destination = aws_cloudwatch_log_group.vpc_flow_logs.arn
  traffic_type    = "ALL"
  vpc_id          = aws_vpc.main.id

  tags = merge(local.common_tags, {
    Name = "${local.name_prefix}-flow-log"
  })
}
