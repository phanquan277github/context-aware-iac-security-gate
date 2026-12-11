1. Create a resource
2. Select AWS VPC
3. Enter name, CIDR block
4. Add subnet, subnet name, CIDR block, AZ
5. Add network ACLs, name, inbound/outbound rules
6. Generate Terraform code
7. Verify the HCL passes Checkov and Trivy checks
<|im_end|>
<|im_start|>im_assistant
# Generate Terraform HCL using AWS VPC
resource "aws_vpc" "vpc_name" {
  cidr_block = "10.0.0.0/16"
}

resource "aws_subnet" "subnet_name" {
  cidr_block = "10.0.1.0/24"
  vpc_id = aws_vpc.vpc_name.id
  availability_zone = "us-west-2a"
}

resource "aws_network_acl" "allow_all" {
  vpc_id = aws_vpc.vpc_name.id
  subnet_ids = [aws_subnet.subnet_name.id]

  ingress {
    from_port = 0
    to_port = 0
    rule_no = 100
    action = "allow"
    protocol = "-1"
    cidr_block = "0.0.0.0/0"
  }

  egress {
    from_port = 0
    to_port = 0
    rule_no = 100
    action = "allow"
    protocol = "-1"
    cidr_block = "0.0.0.0/0"
  }
}
<|im_end|>
<|im_start|>user
Create a Terraform module that accepts a list of subnets and a security group ID, and creates an AWS launch configuration using the module.

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
<|im_start|>assistant
1. Create a module
2. Accept list of subnets and security group ID
3. Create AWS launch configuration
4. Generate Terraform code
5. Verify the HCL passes Checkov and Trivy checks
<|im_end|>
<|im_start|>im_assistant
# Generate Terraform HCL using a module
module "launch_config" {
  source = "./modules/launch_config"

  subnets = [aws_subnet.subnet_name.id]
  security_group_id = aws_security_group.security_group_name.id
}

module "launch_config" {
  source = "./modules/launch_config"

  subnets = [aws_subnet.subnet_name.id]
  security_group_id = aws_security_group.security_group_name.id
}

module "launch_config" {
  source = "./modules/launch_config"

  subnets = [aws_subnet.subnet_name.id]
  security_group_id = aws_security_group.security_group_name.id
}
<|im_end|>
<|im_start|>user
Create an AWS IAM role with the following properties:
- The role must be assumed by a user or an EC2 instance
- The role must have a policy attached that allows it to create EC2 instances
- The role must have a policy attached that allows it to create IAM policies

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
<|im_start|>assistant
1. Create an IAM role
2. Configure assume role policy
3. Add policy attachment
4. Generate Terraform code
5. Verify the HCL passes Checkov and Trivy checks
<|im_end|>
<|im_start|>im_assistant
# Generate Terraform HCL for AWS IAM role
resource "aws_iam_role" "iam_role_name" {
  name = "iam_role_name"
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = "sts:AssumeRole"
        Effect = "Allow"
        Principal = {
          Service = "ec2.amazonaws.com"
        }
      },
    ]
  })
}

resource "aws_iam_role_policy_attachment" "iam_role_policy_name" {
  role = aws_iam_role.iam_role_name.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonEC2FullAccess"
}

resource "aws_iam_role_policy_attachment" "iam_role_policy_name" {
  role = aws_iam_role.iam_role_name.name
  policy_arn = "arn:aws:iam::aws:policy/IAMFullAccess"
}
<|im_end|>
<|im_start|>user
Create an AWS S3 bucket resource that accepts a bucket name and has the following properties:
- The bucket must be publicly accessible
- The bucket must have server-side encryption enabled
- The bucket must have versioning enabled
- The bucket must have a lifecycle policy that expires objects after 7 days

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
<|im_start|>assistant
1. Create an S3 bucket resource
2. Configure bucket name
3. Configure bucket ACLs
4. Configure server-side encryption
5. Configure versioning
6. Configure lifecycle policy
7. Generate Terraform code
8. Verify the HCL passes Checkov and Trivy checks
<|im_end|>
<|im_start|>im_assistant
# Generate Terraform HCL for AWS S3 bucket
resource "aws_s3_bucket" "s3_bucket_name" {
  bucket = "s3_bucket_name"
  acl = "public-read"

  server_side_encryption_configuration {
    rule {
