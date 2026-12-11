terraform {
  required_version = ">= 1.3"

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

# Security Control: Use a Customer-Managed Key (CMK) for encrypting logs
resource "aws_kms_key" "flow_logs_key" {
  description             = "KMS key for encrypting VPC Flow Logs"
  deletion_window_in_days = 7
  enable_key_rotation     = true
  tags = {
    Name = "vpc-flow-logs-key"
  }
}

# Security Control: Enable logging and monitoring with VPC Flow Logs
resource "aws_cloudwatch_log_group" "flow_logs" {
  name              = "/aws/vpc/flow-logs/main"
  retention_in_days = 90
  kms_key_id        = aws_kms_key.flow_logs_key.arn
  tags = {
    Name = "vpc-flow-logs-group"
  }
}

# Security Control: Apply least-privilege IAM policy for VPC Flow Logs service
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
  name               = "vpc-flow-logs-role"
  assume_role_policy = data.aws_iam_policy_document.flow_logs_assume_role.json
  tags = {
    Name = "vpc-flow-logs-role"
  }
}

data "aws_iam_policy_document" "flow_logs" {
  statement {
    effect = "Allow"
    actions = [
      "logs:CreateLogStream",
      "logs:PutLogEvents",
      "logs:DescribeLogStreams"
    ]
    resources = [aws_cloudwatch_log_group.flow_logs.arn]
  }
}

resource "aws_iam_role_policy" "flow_logs" {
  name   = "vpc-flow-logs-policy"
  role   = aws_iam_role.flow_logs.id
  policy = data.aws_iam_policy_document.flow_logs.json
}

# Core VPC resource with IPv6 support enabled
resource "aws_vpc" "main" {
  cidr_block                       = "10.0.0.0/16"
  assign_generated_ipv6_cidr_block = true
  enable_dns_support               = true
  enable_dns_hostnames             = true

  tags = {
    Name = "main-vpc"
  }
}

# Security Control: Enable VPC Flow Logs for traffic monitoring
resource "aws_vpc_flow_log" "main" {
  iam_role_arn         = aws_iam_role.flow_logs.arn
  log_destination_type = "cloud-watch-logs"
  log_group_name       = aws_cloudwatch_log_group.flow_logs.name
  traffic_type         = "ALL"
  vpc_id               = aws_vpc.main.id

  depends_on = [aws_iam_role_policy.flow_logs]

  tags = {
    Name = "main-vpc-flow-log"
  }
}

# Security Control: Place resources in private subnets
# This subnet has no route to an Internet Gateway for inbound traffic.
resource "aws_subnet" "private_ipv6" {
  vpc_id            = aws_vpc.main.id
  cidr_block        = "10.0.1.0/24"
  availability_zone = "us-east-1a"

  # Assign an IPv6 CIDR from the VPC's allocated range
  ipv6_cidr_block = cidrsubnet(aws_vpc.main.ipv6_cidr_block, 8, 1)

  tags = {
    Name = "private-ipv6-subnet"
  }
}

# The Egress-Only Internet Gateway to allow outbound IPv6 traffic
resource "aws_egress_only_internet_gateway" "main" {
  vpc_id = aws_vpc.main.id

  tags = {
    Name = "main-eoigw"
  }
}

# Route table for the private subnet
resource "aws_route_table" "private_ipv6" {
  vpc_id = aws_vpc.main.id

  tags = {
    Name = "private-ipv6-rt"
  }
}

# Security Control: Route for IPv6 traffic to the Egress-Only Internet Gateway
# This allows outbound connections but prevents the internet from initiating inbound connections.
resource "aws_route" "egress_only_ipv6" {
  route_table_id              = aws_route_table.private_ipv6.id
  destination_ipv6_cidr_block = "::/0"
  egress_only_gateway_id      = aws_egress_only_internet_gateway.main.id
}

# Associate the route table with the private subnet
resource "aws_route_table_association" "private_ipv6" {
  subnet_id      = aws_subnet.private_ipv6.id
  route_table_id = aws_route_table.private_ipv6.id
}

# Security Control: Network ACL with minimal required ingress/egress
# Default deny-all, with explicit rules for outbound traffic and inbound responses.
resource "aws_network_acl" "private" {
  vpc_id     = aws_vpc.main.id
  subnet_ids = [aws_subnet.private_ipv6.id]

  # Allow outbound HTTPS/HTTP traffic
  egress {
    protocol   = "tcp"
    rule_no    = 100
    action     = "allow"
    cidr_block = "0.0.0.0/0"
    from_port  = 443
    to_port    = 443
  }
  egress {
    protocol   = "tcp"
    rule_no    = 110
    action     = "allow"
    cidr_block = "0.0.0.0/0"
    from_port  = 80
    to_port    = 80
  }
  # Allow outbound HTTPS/HTTP over IPv6
  egress {
    protocol   = "tcp"
    rule_no    = 120
    action     = "allow"
    ipv6_cidr_block = "::/0"
    from_port  = 443
    to_port    = 443
  }
  egress {
    protocol   = "tcp"
    rule_no    = 130
    action     = "allow"
    ipv6_cidr_block = "::/0"
    from_port  = 80
    to_port    = 80
  }
  # Allow inbound responses on ephemeral ports
  ingress {
    protocol   = "tcp"
    rule_no    = 100
    action     = "allow"
    cidr_block = "0.0.0.0/0"
    from_port  = 1024
    to_port    = 65535
  }
  # Allow inbound responses on ephemeral ports for IPv6
  ingress {
    protocol   = "tcp"
    rule_no    = 110
    action     = "allow"
    ipv6_cidr_block = "::/0"
    from_port  = 1024
    to_port    = 65535
  }

  tags = {
    Name = "private-nacl"
  }
}
