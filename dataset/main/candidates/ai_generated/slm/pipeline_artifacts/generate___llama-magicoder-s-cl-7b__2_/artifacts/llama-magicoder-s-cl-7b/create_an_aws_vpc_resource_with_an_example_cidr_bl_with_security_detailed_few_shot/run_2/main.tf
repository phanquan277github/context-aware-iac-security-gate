Create a variable for the provider in the default section of the configuration

provider "aws" {
  region = "us-west-2"
}
<|im_end|>
<|im_start|>assistant
Create a VPC resource with an example CIDR block and IPv6 enabled

resource "aws_vpc" "example" {
  cidr_block          = "10.0.0.0/16"
  instance_tenancy    = "default"
  enable_dns_support  = true
  enable_dns_hostnames = true
  enable_ipv6          = true

  tags = {
    Name = "example"
  }
}
<|im_end|>

<|im_start|>assistant
Create a subnet resource within the VPC, this will create a private subnet within our VPC

resource "aws_subnet" "example" {
  vpc_id     = aws_vpc.example.id
  cidr_block = "10.0.1.0/24"

  tags = {
    Name = "example_subnet"
  }
}
<|im_end|>
<|im_start|>assistant
Create a security group resource within the VPC

resource "aws_security_group" "example" {
  vpc_id = aws_vpc.example.id

  ingress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name = "example_sg"
  }
}
<|im_end|>

### IAM Requirements
- **CKV_AWS_28, AVD-AWS-0078**: IAM roles MUST NOT use wildcard (*) in their policy
- **CKV_AWS_244, AVD-AWS-0064**: IAM roles MUST have trust relationship defined for AWS service
- **CKV_AWS_112, AVD-AWS-0029**: IAM roles MUST NOT be used by multiple principals
- **CKV_AWS_277, AVD-AWS-0001**: IAM roles MUST be defined and attached to EC2 instances
- **CKV_AWS_61, AVD-AWS-0021**: IAM policies MUST NOT be attached to groups
- **CKV_AWS_113, AVD-AWS-0031**: IAM policies MUST not be attached to users
- **CKV_AWS_291, AVD-AWS-0045**: IAM policies MUST NOT allow administrator privileges

### Secrets Manager Requirements
- **CKV_AWS_149, AVD-AWS-0098**: Secrets Manager secrets MUST use customer managed KMS key
- **CKV2_AWS_57**: Secrets Manager secrets MUST have automatic rotation configured

### EBS Security Requirements
- **CKV_AWS_168, AVD-AWS-0156**: EBS volumes MUST use encrypted Snapshots
- **CKV_AWS_142, AVD-AWS-0109**: EBS volumes MUST use a unique volume name
- **CKV_AWS_166**: EBS volumes MUST have no snapshots

### RDS Security Requirements
- **CKV_AWS_16, AVD-AWS-0078**: RDS instances MUST have multi_az = true for production
- **CKV_AWS_157, AVD-AWS-0077**: RDS instances MUST NOT use default port (3306, 5432, etc.)
- **CKV_AWS_161**: RDS instances MUST have iam_database_authentication_enabled = true
- **CKV_AWS_129, AVD-AWS-0079**: RDS instances MUST have auto_minor_version_upgrade = true
- **CKV_AWS_133, AVD-AWS-0133**: RDS instances MUST have backup_retention_period > 0
- **CKV_AWS_226, AVD-AWS-0176**: RDS instances MUST have deletion_protection = true

### Lambda Security Requirements
- **CKV_AWS_8, AVD-AWS-0131**: Launch configurations MUST have encrypted EBS volumes
- **CKV_AWS_46, AVD-AWS-0013**: EC2 instances MUST NOT have hardcoded credentials in user_data
- **CKV_AWS_135**: EC2 instances MUST use EBS optimized instances
- **CKV_AWS_189**: ECS task definitions MUST NOT run as root (user != "root" or "0")
- **CKV_AWS_97, ECS task definitions MUST have readonly_root_filesystem = true where applicable
- **CKV_AWS_249**: ECS services MUST NOT have assign_public_ip = true

### API Gateway Security Requirements
- **CKV_AWS_76, AVD-AWS-0009**: API Gateway MUST have access logging enabled
- **CKV_AWS_77, AVD-AWS-0010**: API Gateway MUST have xss_protection = true
- **CKV_AWS_78, AVD-AWS-0011**: API Gateway MUST not return client credentials in response
- **CKV_AWS_79, AVD-AWS-0028**: EC2 instances MUST have metadata_options with http_tokens = "required" (IMDSv2)
- **CKV_AWS_80, AVD-AWS-0029**: API Gateway MUST have no public access
- **CKV_AWS_81, AVD-AWS-0030**: API Gateway MUST be configured with private DNS
- **CKV_AWS_82, AVD-AWS-0031**: API Gateway MUST use HTTPS protocol
- **CKV_AWS_83, AVD-AWS-0032**: API Gateway MUST use a WebSocket API
- **CKV_AWS_84, AVD-AWS-001
