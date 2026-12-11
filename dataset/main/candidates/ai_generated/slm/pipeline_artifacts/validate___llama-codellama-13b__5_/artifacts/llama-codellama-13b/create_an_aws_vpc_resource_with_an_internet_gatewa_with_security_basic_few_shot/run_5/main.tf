provider "aws" {
  region = "us-east-1"
}

resource "aws_vpc" "example" {
  cidr_block = "10.0.0.0/16"
}

resource "aws_subnet" "public" {
  count                   = 3
  cidr_block              = cidrsubnet(aws_vpc.example.cidr_block, 8, count.index)
  vpc_id                  = aws_vpc.example.id
  map_public_ip_on_launch = true
  availability_zone       = "us-east-1${count.index + 1}"
}

resource "aws_subnet" "private" {
  count             = 3
  cidr_block        = cidrsubnet(aws_vpc.example.cidr_block, 8, count.index + 3)
  vpc_id            = aws_vpc.example.id
  availability_zone = "us-east-1${count.index + 1}"
}

resource "aws_security_group" "app_sg" {
  name        = "app-sg"
  description = "Security group for application tier"
  vpc_id      = aws_vpc.example.id

  # Ingress restricted to specific CIDR - no 0.0.0.0/0
  ingress {
    description = "HTTPS from public subnets"
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = aws_subnet.public.*.cidr_block
  }

  # Egress restricted to required destinations
  egress {
    description = "HTTPS to all"
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  egress {
    description = "All to private subnets"
    from_port   = 0
    to_port     = 65535
    protocol    = "tcp"
    cidr_blocks = aws_subnet.private.*.cidr_block
  }
}

resource "aws_iam_role" "example" {
  name = "app-role"

  assume_role_policy = <<EOF
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Action": "sts:AssumeRole",
      "Principal": {
        "Service": "ec2.amazonaws.com"
      },
      "Effect": "Allow",
      "Sid": ""
    }
  ]
}
EOF
}

resource "aws_iam_policy" "example" {
  name        = "app-policy"
  description = "Policy for application tier"

  policy = <<EOF
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Action": [
        "s3:GetObject",
        "s3:PutObject",
        "s3:ListBucket",
        "dynamodb:*"
      ],
      "Effect": "Allow",
      "Resource": "*"
    }
  ]
}
EOF
}

resource "aws_iam_role_policy_attachment" "example" {
  role       = aws_iam_role.example.name
  policy_arn = aws_iam_policy.example.arn
}

resource "aws_instance" "example" {
  ami                    = "ami-001c27534f4569072"
  instance_type          = "t2.micro"
  subnet_id              = aws_subnet.public[0].id
  vpc_security_group_ids = [aws_security_group.app_sg.id]
}

resource "aws_eip" "example" {
  instance = aws_instance.example.id
}

resource "aws_eip_association" "example" {
  instance_id   = aws_instance.example.id
  allocation_id = aws_eip.example.id
}
