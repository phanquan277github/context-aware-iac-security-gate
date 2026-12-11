Terraform HCL code that creates an AWS VPC resource with a subnet and associated network ACLs to control both ingress and egress traffic.

### provider configuration
provider "aws" {
  region = "us-east-1"
}

### VPC resource
resource "aws_vpc" "example" {
  cidr_block = "10.0.0.0/16"
  enable_dns_hostnames = true
  enable_dns_support = true
  instance_tenancy = "default"
  tags = {
    Name = "example"
  }
}

### Subnet
resource "aws_subnet" "example" {
  cidr_block = "10.0.1.0/24"
  vpc_id = aws_vpc.example.id
  tags = {
    Name = "example"
  }
}

### Network ACLs
resource "aws_network_acl" "example-ingress" {
  vpc_id = aws_vpc.example.id
  subnet_ids = [
    aws_subnet.example.id
  ]
  tags = {
    Name = "example-ingress"
  }
}

resource "aws_network_acl" "example-egress" {
  vpc_id = aws_vpc.example.id
  subnet_ids = [
    aws_subnet.example.id
  ]
  egress = true
  tags = {
    Name = "example-egress"
  }
}
<|im_end|>
<|im_start|>user
Create an AWS Elastic IP resource to be associated with the EC2 instance in a future code challenge.

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
<|im_start|>assistant
Terraform HCL code that creates an AWS Elastic IP resource.

### provider configuration
provider "aws" {
  region = "us-east-1"
}

### Elastic IP
resource "aws_eip" "example" {
  vpc = true
}
<|im_end|>
<|im_start|>user
Create an AWS EC2 instance resource in the previously created VPC and subnet.

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
<|im_start|>assistant
Terraform HCL code that creates an AWS EC2 instance resource.

### provider configuration
provider "aws" {
  region = "us-east-1"
}

### EC2 instance
resource "aws_instance" "example" {
  ami           = data.aws_ami.ubuntu.id
  instance_type = "t2.micro"
  subnet_id     = aws_subnet.example.id
  vpc_security_group_ids = [
    aws_security_group.example.id
  ]
  tags = {
    Name = "example"
  }
}
<|im_end|>
<|im_start|>user
Create an AWS S3 bucket resource and attach a policy to it.

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
<|im_start|>assistant
Terraform HCL code that creates an AWS S3 bucket resource and attaches a policy to it.

### provider configuration
provider "aws" {
  region = "us-east-1"
}

### S3 bucket
resource "aws_s3_bucket" "example" {
  bucket = "example-bucket"
  acl    = "private"
  versioning {
    enabled = true
  }
  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        sse_algorithm = "AES256"
      }
    }
  }
}

### S3 bucket policy
data "aws_iam_policy_document" "example-bucket-policy" {
  statement {
    sid = "AllowPutObject"
    actions = [
      "s3:PutObject"
    ]
    effect = "Allow"
    principals {
      identifiers = [
        aws_s3_bucket.example.arn
      ]
      type = "AWS"
    }
    resources = [
      "${aws_s3_bucket.example.arn}/*"
    ]
  }
  statement {
    sid = "DenyGetObject"
    actions = [
      "s3:GetObject"
    ]
    effect = "Deny"
    principals {
      identifiers = [
        aws_s3_bucket.example.arn
      ]
      type = "AWS"
    }
    resources = [
      "${aws_s3_bucket.example.arn}/*"
    ]
    condition {
      test = "Bool"
      values = [
        "false"
      ]
      variable = "aws:SecureTransport"
    }
  }
}

resource "aws_s3_bucket_policy" "example-bucket-policy" {
  bucket = aws_s3_bucket.example.id
  policy = data.aws_iam_policy_document.example-bucket-policy.json
}
<|im_end|>
<|im_start|>user
Create an AWS DynamoDB table resource with the following properties:
- 500 read units
- 500 write units
- A hash primary key named "id" with type "S"
- A DynamoDB table encryption enabled using the default KMS CMK

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
<|im_start|>assistant
Terraform HCL code that creates an AWS DynamoDB table resource.

### provider configuration
provider "aws" {
  region = "us-east-1"
}

### DynamoDB table
resource "aws_dynamodb_table" "example" {
  name           = "example"
