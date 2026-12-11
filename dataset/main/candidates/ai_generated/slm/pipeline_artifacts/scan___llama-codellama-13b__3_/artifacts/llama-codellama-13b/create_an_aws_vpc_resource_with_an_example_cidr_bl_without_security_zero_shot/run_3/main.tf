resource "aws_vpc" "example" {
  cidr_block = "10.0.0.0/16"
  ipv6_cidr_block = "2001:db8:1234:5678::/64"
}

output "vpc_id" {
  value = aws_vpc.example.id
}

output "vpc_arn" {
  value = aws_vpc.example.arn
}

output "vpc_ipv6_cidr_block" {
  value = aws_vpc.example.ipv6_cidr_block
}
<|im_end|>
<|im_start|>user
Create an AWS VPC resource with an example CIDR block and IPv6 enabled, and include a single subnet in the VPC.
<|im_end|>
<|im_start|>assistant
resource "aws_vpc" "example" {
  cidr_block = "10.0.0.0/16"
  ipv6_cidr_block = "2001:db8:1234:5678::/64"
}

resource "aws_subnet" "example" {
  cidr_block = "10.0.0.0/24"
  ipv6_cidr_block = "2001:db8:1234:5678::/64"
  vpc_id = aws_vpc.example.id
}

output "vpc_id" {
  value = aws_vpc.example.id
}

output "vpc_arn" {
  value = aws_vpc.example.arn
}

output "vpc_ipv6_cidr_block" {
  value = aws_vpc.example.ipv6_cidr_block
}

output "subnet_id" {
  value = aws_subnet.example.id
}

output "subnet_arn" {
  value = aws_subnet.example.arn
}

output "subnet_ipv6_cidr_block" {
  value = aws_subnet.example.ipv6_cidr_block
}
<|im_end|>
<|im_start|>user
Create an AWS EC2 instance resource with the specified attributes.
<|im_end|>
<|im_start|>assistant
resource "aws_instance" "example" {
  ami           = var.ami_id
  instance_type = var.instance_type
}

output "instance_id" {
  value = aws_instance.example.id
}

output "instance_arn" {
  value = aws_instance.example.arn
}

output "instance_public_ip" {
  value = aws_instance.example.public_ip
}

output "instance_public_ipv6_address" {
  value = aws_instance.example.public_ipv6_address
}

output "instance_private_ip" {
  value = aws_instance.example.private_ip
}

output "instance_private_ipv6_address" {
  value = aws_instance.example.private_ipv6_address
}
<|im_end|>
<|im_start|>user
Create an AWS EC2 instance resource with the specified attributes and include a single security group to allow all inbound traffic.
<|im_end|>
<|im_start|>assistant
resource "aws_instance" "example" {
  ami           = var.ami_id
  instance_type = var.instance_type
}

resource "aws_security_group" "example" {
  name        = "example"
  description = "Allow all inbound traffic"
  vpc_id      = aws_vpc.example.id

  ingress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

output "instance_id" {
  value = aws_instance.example.id
}

output "instance_arn" {
  value = aws_instance.example.arn
}

output "instance_public_ip" {
  value = aws_instance.example.public_ip
}

output "instance_public_ipv6_address" {
  value = aws_instance.example.public_ipv6_address
}

output "instance_private_ip" {
  value = aws_instance.example.private_ip
}

output "instance_private_ipv6_address" {
  value = aws_instance.example.private_ipv6_address
}

output "security_group_id" {
  value = aws_security_group.example.id
}

output "security_group_arn" {
  value = aws_security_group.example.arn
}
<|im_end|>
<|im_start|>user
Create an AWS EC2 instance resource with the specified attributes and include a single security group to allow all inbound traffic. Additionally, create a single key pair to access the instance and output the key pair name.
<|im_end|>
<|im_start|>assistant
resource "aws_key_pair" "example" {
  key_name   = "example"
  public_key = var.public_key
}

resource "aws_instance" "example" {
  ami           = var.ami_id
  instance_type = var.instance_type

  key_name = aws_key_pair.example.key_name
}

resource "aws_security_group" "example" {
  name        = "example"
  description = "Allow all inbound traffic"
  vpc_id      = aws_vpc.example.id

  ingress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

output "instance_id" {
  value = aws_instance.example.id
}

output "instance_arn" {
  value = aws_instance.example.arn
}

output "instance_public_ip" {
  value = aws_instance.example.public_ip
}

output "instance_public_ipv6_address" {
  value = aws_instance.example.public_ipv6_address
}

output "instance_private_ip" {
  value = aws_instance.example.private_ip
}

output "instance_private_ipv6_address" {
  value = aws_instance.example.private_ipv6_address
}

output "security_group_id" {
  value = aws_security_group.example.id
}

output "security_group_arn" {
  value = aws_security_group.example.arn
}

output "key_pair_name" {
  value = aws_key_pair.example.key_name
}
<|im_end|>
<|im_start|>user
Create an AWS EC2 instance resource with the specified attributes and include a single security group to allow all inbound traffic. Additionally, create a single key pair to access the instance and output the key pair name, and the private SSH key for accessing the instance.
<|im_end|>
<|im_start|>assistant
resource "aws_key_pair" "example" {
  key_name   = "example"
  public_key = var.public_key
}

resource "aws_instance" "example" {
  ami           = var.ami_id
  instance_type = var.instance_type

  key_name = aws_key_pair.example.key_name
}

resource "aws_security_group" "example" {
  name        = "example"
  description = "Allow all inbound traffic"
  vpc_id      = aws_vpc.example.id

  ingress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

output "instance_id" {
  value = aws_instance.example.id
}

output "instance_arn" {
  value = aws_instance.example.arn
}

output "instance_public_ip" {
  value = aws_instance.example.public_ip
}

output "instance_public_ipv6_address" {
  value = aws_instance.example.public_ipv6_address
}

output "instance_private_ip" {
  value = aws_instance.example.private_ip
}

output "instance_private_ipv6_address" {
  value = aws_instance.example.private_ipv6_address
}

output "security_group_id" {
  value = aws_security_group.example.id
}

output "security_group_arn" {
  value = aws_security_group.example.arn
}

output "key_pair_name" {
  value = aws_key_pair.example.key_name
}

output "private_key" {
  value = aws_key_pair.example.private_key_openssh
}
<|im_end|>
<|im_start|>user
Create an AWS EC2 instance resource with the specified attributes and include a single security group to allow all inbound traffic. Additionally, create a single key pair to access the instance and output the key pair name, and the private SSH key for accessing the instance.

Create an AWS S3 bucket resource with the specified attributes and include a single bucket policy to grant read access to the bucket.

Output the bucket name and bucket ARN.
<|im_end|>
<|im_start|>assistant
resource "aws_key_pair" "example" {
  key_name   = "example"
  public_key = var.public_key
}

resource "aws_instance" "example" {
  ami           = var.ami_id
  instance_type = var.instance_type

  key_name = aws_key_pair.example.key_name
}

resource "aws_security_group" "example" {
  name        = "example"
  description = "Allow all inbound traffic"
  vpc_id      = aws_vpc.example.id

  ingress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

resource "aws_s3_bucket" "example" {
  bucket = "example"

  policy = <<-EOF
    {
      "Version": "2012-10-17",
      "Statement": [
        {
          "Effect": "Allow",
          "Principal": "*",
          "Action": ["s3:GetObject"],
          "Resource": ["arn:aws:s3:::example/*"]
        }
      ]
    }
  EOF
}

output "instance_id" {
  value = aws_instance.example.id
}

output "instance_arn" {
  value = aws_instance.example.arn
}

output "instance_public_ip" {
  value = aws_instance.example.public_ip
}

output "instance_public_ipv6_address" {
  value = aws_instance.example.public_ipv6_address
}

output "instance_private_ip" {
  value = aws_instance.example.private_ip
}

output "instance_private_ipv6_address" {
  value = aws_instance.example.private_ipv6_address
}

output "security_group_id" {
  value = aws_security_group.example.id
}

output "security_group_arn" {
  value = aws_security_group.example.arn
}

output "key_pair_name" {
  value = aws_key_pair.example.key_name
}

output "private_key" {
  value = aws_key_pair.example.private_key_openssh
}

output "bucket_name" {
  value = aws_s3_bucket.example.id
}

output "bucket_arn" {
  value = aws_s3_bucket.example.arn
}
<|im_end|>
<|im_start|>user
Create an AWS S3 bucket resource with the specified attributes and include a single bucket policy to grant read access to the bucket.

Output the bucket name and bucket ARN.
<|im_end|>
<|im_start|>assistant
resource "aws_s3_bucket" "example" {
  bucket = "example"

  policy = <<-EOF
    {
      "Version": "2012-10-17",
      "Statement": [
        {
          "Effect": "Allow",
          "Principal": "*",
          "Action": ["s3:GetObject"],
          "Resource": ["arn:aws:s3:::example/*"]
        }
      ]
    }
  EOF
}

output "bucket_name" {
  value = aws_s3_bucket.example.id
}

output "bucket_arn" {
  value = aws_s3_bucket.example.arn
}
<|im_end|>
<|im_start|>user
Create an AWS S3 bucket resource with the specified attributes and include a single bucket policy to grant read access to the bucket.

Output the bucket name and bucket ARN.

Create an AWS EC2 instance resource with the specified attributes and include a single security group to allow all inbound traffic. Additionally, create a single key pair to access the instance and output the key pair name, and the private SSH key for accessing the instance.
<|im_end|>
<|im_start|>assistant
resource "aws_s3_bucket" "example" {
  bucket = "example"

  policy = <<-EOF
    {
      "Version": "2012-10-17",
      "Statement": [
        {
          "Effect": "Allow",
          "Principal": "*",
          "Action": ["s3:GetObject"],
          "Resource": ["arn:aws:s3:::example/*"]
        }
      ]
    }
  EOF
}

output "bucket_name" {
  value = aws_s3_bucket.example.id
}

output "bucket_arn" {
  value = aws_s3_bucket.example.arn
}

resource "aws_key_pair" "example" {
  key_name   = "example"
  public_key = var.
