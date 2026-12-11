terraform {
  required_version = ">= 1.0"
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

#
# VPC Resource
#
resource "aws_vpc" "main" {
  cidr_block           = "10.0.0.0/16"
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = {
    Name        = "secure-vpc"
    Environment = "production"
    ManagedBy   = "Terraform"
  }
}

#
# Subnet Resource (Private)
#
resource "aws_subnet" "private" {
  vpc_id            = aws_vpc.main.id
  cidr_block        = "10.0.1.0/24"
  availability_zone = "us-east-1a" # Specify your desired AZ

  # Security Control: Ensure subnets are private by default, preventing automatic assignment of public IPs.
  map_public_ip_on_launch = false

  tags = {
    Name      = "secure-private-subnet"
    Tier      = "Private"
    ManagedBy = "Terraform"
  }
}

#
# Network ACL for fine-grained traffic control
#
resource "aws_network_acl" "main" {
  vpc_id = aws_vpc.main.id

  # Security Control: Custom NACLs provide stateless, granular traffic control.
  # By default, a custom NACL denies all traffic until explicit allow rules are added.

  tags = {
    Name      = "secure-nacl"
    ManagedBy = "Terraform"
  }
}

# Security Control: Associate the custom NACL with the private subnet.
resource "aws_network_acl_association" "main" {
  network_acl_id = aws_network_acl.main.id
  subnet_id      = aws_subnet.private.id
}

#
# Network ACL Ingress Rules (Least Privilege)
#

# Security Control: Allow inbound HTTPS traffic from any source.
resource "aws_network_acl_rule" "allow_inbound_https" {
  network_acl_id = aws_network_acl.main.id
  rule_number    = 100
  egress         = false
  protocol       = "tcp"
  rule_action    = "allow"
  cidr_block     = "0.0.0.0/0"
  from_port      = 443
  to_port        = 443
}

# Security Control: Allow inbound ephemeral port responses for outbound connections.
resource "aws_network_acl_rule" "allow_inbound_ephemeral" {
  network_acl_id = aws_network_acl.main.id
  rule_number    = 110
  egress         = false
  protocol       = "tcp"
  rule_action    = "allow"
  cidr_block     = "0.0.0.0/0"
  from_port      = 1024
  to_port        = 65535
}


#
# Network ACL Egress Rules (Least Privilege)
#

# Security Control: Allow outbound HTTPS traffic.
resource "aws_network_acl_rule" "allow_outbound_https" {
  network_acl_id = aws_network_acl.main.id
  rule_number    = 100
  egress         = true
  protocol       = "tcp"
  rule_action    = "allow"
  cidr_block     = "0.0.0.0/0"
  from_port      = 443
  to_port        = 443
}

# Security Control: Allow outbound DNS requests for name resolution.
resource "aws_network_acl_rule" "allow_outbound_dns_udp" {
  network_acl_id = aws_network_acl.main.id
  rule_number    = 110
  egress         = true
  protocol       = "udp"
  rule_action    = "allow"
  cidr_block     = "0.0.0.0/0"
  from_port      = 53
  to_port        = 53
}

resource "aws_network_acl_rule" "allow_outbound_dns_tcp" {
  network_acl_id = aws_network_acl.main.id
  rule_number    = 111
  egress         = true
  protocol       = "tcp"
  rule_action    = "allow"
  cidr_block     = "0.0.0.0/0"
  from_port      = 53
  to_port        = 53
}


#
# Logging and Monitoring: VPC Flow Logs
#

# Security Control: A log group to store VPC flow logs.
resource "aws_cloudwatch_log_group" "vpc_flow_logs" {
  name              = "/aws/vpc/flow-logs/${aws_vpc.main.id}"
  retention_in_days = 90 # Set a reasonable retention period for audit and analysis.
}

# Security Control: A least-privilege IAM Role for the VPC Flow Logs service.
resource "aws_iam_role" "vpc_flow_logs_role" {
  name = "vpc-flow-logs-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17",
    Statement = [
      {
        Action = "sts:AssumeRole",
        Effect = "Allow",
        Principal = {
          Service = "vpc-flow-logs.amazonaws.com"
        },
      },
    ]
  })
}

# Security Control: A least-privilege IAM policy allowing log publishing.
resource "aws_iam_policy" "vpc_flow_logs_policy" {
  name = "vpc-flow-logs-policy"
  policy = jsonencode({
    Version = "2012-10-17",
    Statement = [
      {
        Action = [
          "logs:CreateLogStream",
          "logs:PutLogEvents",
          "logs:DescribeLogGroups",
          "logs:DescribeLogStreams"
        ],
        Effect   = "Allow",
        Resource = "${aws_cloudwatch_log_group.vpc_flow_logs.arn}:*",
      },
    ]
  })
}

resource "aws_iam_role_policy_attachment" "vpc_flow_logs_attach" {
  role       = aws_iam_role.vpc_flow_logs_role.name
  policy_arn = aws_iam_policy.vpc_flow_logs_policy.arn
}

# Security Control: Enable VPC Flow Logs for all traffic.
resource "aws_flow_log" "main" {
  iam_role_arn         = aws_iam_role.vpc_flow_logs_role.arn
  log_destination_type = "cloud-watch-logs"
  log_group_name       = aws_cloudwatch_log_group.vpc_flow_logs.name
  traffic_type         = "ALL"
  vpc_id               = aws_vpc.main.id

  # Ensure the role is ready before creating the flow log.
  depends_on = [aws_iam_role_policy_attachment.vpc_flow_logs_attach]
}
