resource "aws_s3_bucket" "test-bucket" {
  bucket = "test-bucket"
  acl    = "private"
  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        sse_algorithm     = "AES256"
        kms_master_key_id = null
      }
    }
  }
  force_destroy = true
  tags = var.common_tags
}

resource "aws_s3_bucket_public_access_block" "test-bucket" {
  bucket = aws_s3_bucket.test-bucket.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

variable "common_tags" {
  type = map(string)
}
<|im_end|>
<|im_start|>user
I need a Terraform script that creates an EC2 instance with a security group that allows all traffic for SSH and HTTP, but blocks all other traffic. The script should also create an AMI from the EC2 instance, and use that AMI to create a second EC2 instance.

I need the script to:

1. Create a VPC with 10.0.0.0/16 CIDR block
2. Create a subnet in the VPC with 10.0.0.0/24 CIDR block
3. Create a security group for the EC2 instance with the following rules:
    - All traffic for SSH (22/tcp)
    - All traffic for HTTP (80/tcp)
    - No other traffic
4. Create an EC2 instance in the subnet with the security group and AMI
5. Create an AMI from the EC2 instance
6. Create a second EC2 instance in the subnet with the AMI
7. Ensure the second EC2 instance has the same security group as the first instance
<|im_end|>
<|im_start|>assistant
resource "aws_vpc" "example" {
  cidr_block = "10.0.0.0/16"
}

resource "aws_subnet" "example" {
  cidr_block              = "10.0.0.0/24"
  vpc_id                  = aws_vpc.example.id
  map_public_ip_on_launch = true
}

resource "aws_security_group" "example" {
  vpc_id = aws_vpc.example.id

  ingress {
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  ingress {
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

resource "aws_instance" "example" {
  ami           = "ami-12345678"
  instance_type = "t2.micro"
  subnet_id     = aws_subnet.example.id
  vpc_security_group_ids = [aws_security_group.example.id]

  tags = {
    Name = "example"
  }
}

resource "aws_ami_from_instance" "example" {
  name               = "example-ami"
  source_instance_id = aws_instance.example.id
}

resource "aws_instance" "example_2" {
  ami           = aws_ami_from_instance.example.id
  instance_type = "t2.micro"
  subnet_id     = aws_subnet.example.id
  vpc_security_group_ids = [aws_security_group.example.id]

  tags = {
    Name = "example_2"
  }
}
<|im_end|>
<|im_start|>user
I need a Terraform script that creates an AWS S3 bucket with server-side encryption enabled using AWS KMS. The bucket should be in us-east-1.

I need the script to:

1. Create a KMS key in us-east-1
2. Create an S3 bucket with the KMS key and server-side encryption enabled
3. Create an IAM policy that allows access to the bucket and attach it to the IAM role
<|im_end|>
<|im_start|>assistant
resource "aws_kms_key" "example" {
  description             = "example"
  deletion_window_in_days = 7
}

resource "aws_s3_bucket" "example" {
  bucket = "example"
  acl    = "private"

  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        sse_algorithm     = "aws:kms"
        kms_master_key_id = aws_kms_key.example.arn
      }
    }
  }
}

resource "aws_iam_policy" "example" {
  name        = "example-policy"
  description = "example policy"

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect   = "Allow"
        Action   = "*"
        Resource = aws_s3_bucket.example.arn
      },
    ]
  })
}

resource "aws_iam_role" "example" {
  name = "example-role"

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

resource "aws_iam_role_policy_attachment" "example" {
  role       = aws_iam_role.example.name
  policy_arn = aws_iam_policy.example.arn
}
<|im_end|>
<|im_start|>user
I need a Terraform script that creates an AWS S3 bucket with server-side encryption enabled using AWS SSE-S3. The bucket should be in us-east-1.

I need the script to:

1. Create an S3 bucket with server-side encryption enabled using SSE-S3
2. Create an IAM policy that allows access to the bucket and attach it to the IAM role
<|im_end|>
<|im_start|>assistant
resource "aws_s3_bucket" "example" {
  bucket = "example"
  acl    = "private"

  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        sse_algorithm = "AES256"
      }
    }
  }
}

resource "aws_iam_policy" "example" {
  name        = "example-policy"
  description = "example policy"

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect   = "Allow"
        Action   = "*"
        Resource = aws_s3_bucket.example.arn
      },
    ]
  })
}

resource "aws_iam_role" "example" {
  name = "example-role"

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

resource "aws_iam_role_policy_attachment" "example" {
  role       = aws_iam_role.example.name
  policy_arn = aws_iam_policy.example.arn
}
<|im_end|>
