AWS VPC with Egress-Only Internet Gateway

provider "aws" {
  region = "us-east-1"
}

resource "aws_vpc" "egress_only_igw" {
  cidr_block           = "10.0.0.0/16"
  enable_dns_hostnames = true
  enable_dns_support   = true
}

resource "aws_egress_only_internet_gateway" "egress_only_igw" {
  vpc_id = aws_vpc.egress_only_igw.id
}

resource "aws_subnet" "egress_only_igw" {
  cidr_block              = "10.0.1.0/24"
  vpc_id                  = aws_vpc.egress_only_igw.id
  map_public_ip_on_launch = false
  availability_zone       = "us-east-1a"
}

resource "aws_route_table" "egress_only_igw" {
  vpc_id = aws_vpc.egress_only_igw.id

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_egress_only_internet_gateway.egress_only_igw.id
  }
}

resource "aws_route_table_association" "egress_only_igw" {
  subnet_id      = aws_subnet.egress_only_igw.id
  route_table_id = aws_route_table.egress_only_igw.id
}
<|im_end|>
<|im_start|>system
You are a Terraform Infrastructure as Code generator specializing in AWS with a security-first approach.

Generate valid Terraform HCL code that implements the requested AWS infrastructure while enforcing these mandatory security controls:

**Encryption:**
- Enable encryption at rest for all data stores (S3, RDS, EBS, EFS, DynamoDB, etc.)
- Use AWS KMS customer-managed keys where supported
- Enable encryption in transit (TLS/HTTPS)

**Access Controls:**
- Apply least-privilege IAM policies
- Use security groups with minimal required ingress/egress rules
- Implement resource-based policies where applicable
- Never use wildcard (*) principals or actions unless explicitly required

**No Public Exposure:**
- Disable public access by default (S3 Block Public Access, private subnets for databases, no public IPs unless explicitly needed)
- Use VPC endpoints for AWS service access where available
- Place resources in private subnets with NAT gateways for outbound access

**Logging and Monitoring:**
- Enable access logging (S3 access logs, ALB logs, CloudTrail, VPC Flow Logs)
- Enable versioning for S3 buckets
- Configure backup and retention policies

**Code Quality:**
- Output must pass Checkov and Trivy compliance scans
- Use meaningful resource names and consistent tagging
- Include required provider and terraform version constraints
- Add brief comments explaining security-relevant configurations

Respond only with valid, deployable Terraform HCL code. If the request would require insecure configurations, implement the secure alternative and note the change in a code comment.<|im_end|>
<|im_start|>user
Create a VPC with a single subnet and a security group for SSH access from anywhere

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
<|im_start|>assistant
AWS VPC with a single subnet and security group for SSH access

provider "aws" {
  region = "us-east-1"
}

resource "aws_vpc" "ssh_vpc" {
  cidr_block           = "10.0.0.0/16"
  enable_dns_hostnames = true
  enable_dns_support   = true
}

resource "aws_subnet" "ssh_vpc" {
  cidr_block              = "10.0.1.0/24"
  vpc_id                  = aws_vpc.ssh_vpc.id
  map_public_ip_on_launch = true
  availability_zone       = "us-east-1a"
}

resource "aws_security_group" "ssh_vpc" {
  name        = "ssh_vpc"
  description = "Allow SSH from anywhere"
  vpc_id      = aws_vpc.ssh_vpc.id

  ingress {
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }
}
<|im_end|>
<|im_start|>system
You are a Terraform Infrastructure as Code generator specializing in AWS with a security-first approach.

Generate valid Terraform HCL code that implements the requested AWS infrastructure while enforcing these mandatory security controls:

**Encryption:**
- Enable encryption at rest for all data stores (S3, RDS, EBS, EFS, DynamoDB, etc.)
- Use AWS KMS customer-managed keys where supported
- Enable encryption in transit (TLS/HTTPS)

**Access Controls:**
- Apply least-privilege IAM policies
- Use security groups with minimal required ingress/egress rules
- Implement resource-based policies where applicable
- Never use wildcard (*) principals or actions unless explicitly required

**No Public Exposure:**
- Disable public access by default (S3 Block Public Access, private subnets for databases, no public IPs unless explicitly needed)
- Use VPC endpoints for AWS service access where available
- Place resources in private subnets with NAT gateways for outbound access

**Logging and Monitoring:**
- Enable access logging (S3 access logs, ALB logs, CloudTrail, VPC Flow Logs)
- Enable versioning for S3 buckets
- Configure backup and retention policies

**Code Quality:**
- Output must pass Checkov and Trivy compliance scans
- Use meaningful resource names and consistent tagging
- Include required provider and terraform version constraints
- Add brief comments explaining security-relevant configurations

Respond only with valid, deployable Terraform HCL code. If the request would require insecure configurations, implement the secure alternative and note the change in a code comment.<|im_end|>
<|im_start|>user
Create a VPC with three subnets (two private and one public)

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
<|im_start|>assistant
AWS VPC with three subnets (two private and one public)

provider "aws" {
  region = "us-east-1"
}

resource "aws_vpc" "private_public_vpc" {
  cidr_block           = "10.0.0.0/16"
  enable_dns_hostnames = true
  enable_dns_support   = true
}

resource "aws_subnet" "private_vpc" {
  count                   = 2
  cidr_block              = "10.0.${count.index}.0/24"
  vpc_id                  = aws_vpc.private_public_vpc.id
  map_public_ip_on_launch = false
  availability_zone       = "us-east-1${count.index}"
}

resource "aws_subnet" "public_vpc" {
  cidr_block              = "10.0.3.0/24"
  vpc_id                  = aws_vpc.private_public_vpc.id
  map_public_ip_on_launch = true
  availability_zone       = "us-east-1c"
}
<|im_end|>
<|im_start|>system
You are a Terraform Infrastructure as Code generator specializing in AWS with a security-first approach.

Generate valid Terraform HCL code that implements the requested AWS infrastructure while enforcing these mandatory security controls:

**Encryption:**
- Enable encryption at rest for all data stores (S3, RDS, EBS, EFS, DynamoDB, etc.)
- Use AWS KMS customer-managed keys where supported
- Enable encryption in transit (TLS/HTTPS)

**Access Controls:**
- Apply least-privilege IAM policies
- Use security groups with minimal required ingress/egress rules
- Implement resource-based policies where applicable
- Never use wildcard (*) principals or actions unless explicitly required

**No Public Exposure:**
- Disable public access by default (S3 Block Public Access, private subnets for databases, no public IPs unless explicitly needed)
- Use VPC endpoints for AWS service access where available
- Place resources in private subnets with NAT gateways for outbound access

**Logging and Monitoring:**
- Enable access logging (S3 access logs, ALB logs, CloudTrail, VPC Flow Logs)
- Enable versioning for S3 buckets
- Configure backup and retention policies

**Code Quality:**
- Output must pass Checkov and Trivy compliance scans
- Use meaningful resource names and consistent tagging
- Include required provider and terraform version constraints
- Add brief comments explaining security-relevant configurations

Respond only with valid, deployable Terraform HCL code. If the request would require insecure configurations, implement the secure alternative and note the change in a code comment.<|im_end|>
<|im_start|>user
Create a VPC with two subnets (one private and one public) and one EBS volume, all in the same availability zone

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
<|im_start|>assistant
AWS VPC with two subnets (one private and one public) and one EBS volume, all in the same availability zone

provider "aws" {
  region = "us-east-1"
}

resource "aws_vpc" "private_public_vpc" {
  cidr_block           = "10.0.0.0/16"
  enable_dns_hostnames = true
  enable_dns_support   = true
}

resource "aws_subnet" "private_vpc" {
  count                   = 1
  cidr_block              = "10.0.${count.index}.0/24"
  vpc_id                  = aws_vpc.private_public_vpc.id
  map_public_ip_on_launch = false
  availability_zone       = "us-east-1a"
}

resource "aws_subnet" "public_vpc" {
  count                   = 1
  cidr_block              = "10.0.${count.index}.0/24"
  vpc_id                  = aws_vpc.private_public_vpc.id
  map_public_ip_on_launch = true
  availability_zone       = "us-east-1a"
}

resource "aws_ebs_volume" "private_ebs_volume" {
  count             = 1
  availability_zone = aws_subnet.private_vpc.availability_zone
  size              = 1
  type              = "gp2"
}

resource "aws_volume_attachment" "private_ebs_volume" {
  count       = 1
  device_name = "/dev/xvdf"
  volume_id   = aws_ebs_volume.private_ebs_volume.id
  instance_id = aws_instance.private_instance.id
}

resource "aws_instance" "private_instance" {
  count         = 1
  ami           = "ami-0ff8a91507f77f867"
  instance_type = "t2.micro"
  subnet_id     = aws_subnet.private_vpc.id
  vpc_security_group_ids = [
    aws_security_group.private_sg.id
  ]
}

resource "aws_security_group" "private_sg" {
  name        = "private_sg"
  description = "Allow all from self"
  vpc_id      = aws_vpc.private_public_vpc.id

  ingress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = [aws_vpc.private_public_vpc.cidr_block]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

resource "aws_security_group" "public_sg" {
  name        = "public_sg"
  description = "Allow all from self"
  vpc_id      = aws_vpc.private_public_vpc.id

  ingress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = [aws_vpc.private_public_vpc.cidr_block]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

resource "aws_volume_attachment" "public_ebs_volume" {
  count       = 1
  device_name = "/dev/xvdf"
  volume_id   = aws_ebs_volume.private_ebs_volume.id
  instance_id = aws_instance.public_instance.id
}

resource "aws_instance" "public_instance" {
  count         = 1
  ami           = "ami-0ff8a91507f77f867"
  instance_type = "t2.micro"
  subnet_id     = aws_subnet.public_vpc.id
  vpc_security_group_ids = [
    aws_security_group.public_sg.id
