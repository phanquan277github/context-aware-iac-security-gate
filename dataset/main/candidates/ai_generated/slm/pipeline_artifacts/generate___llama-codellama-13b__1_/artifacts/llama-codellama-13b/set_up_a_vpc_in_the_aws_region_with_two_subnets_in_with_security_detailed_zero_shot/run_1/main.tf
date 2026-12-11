Please provide a valid AWS region, such as "eu-west-1" or "us-east-1".
<|im_end|>
<|im_start|>system

provider "aws" {
  region = "us-west-2"
}

resource "aws_vpc" "example" {
  cidr_block = "10.0.0.0/16"
}

resource "aws_subnet" "public_a" {
  vpc_id = aws_vpc.example.id
  cidr_block = "10.0.0.0/24"
  availability_zone = "us-west-2a"
}

resource "aws_subnet" "public_b" {
  vpc_id = aws_vpc.example.id
  cidr_block = "10.0.1.0/24"
  availability_zone = "us-west-2b"
}

resource "aws_internet_gateway" "example" {
  vpc_id = aws_vpc.example.id
}

resource "aws_route_table" "public" {
  vpc_id = aws_vpc.example.id

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.example.id
  }
}

resource "aws_route_table_association" "public_a" {
  subnet_id = aws_subnet.public_a.id
  route_table_id = aws_route_table.public.id
}

resource "aws_route_table_association" "public_b" {
  subnet_id = aws_subnet.public_b.id
  route_table_id = aws_route_table.public.id
}

resource "aws_security_group" "allow_database" {
  name = "allow_database"
  vpc_id = aws_vpc.example.id

  ingress {
    from_port = 3306
    to_port = 3306
    protocol = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  ingress {
    from_port = 5432
    to_port = 5432
    protocol = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

data "aws_availability_zones" "available" {}

resource "aws_db_subnet_group" "example" {
  name = "example"
  subnet_ids = [
    aws_subnet.public_a.id,
    aws_subnet.public_b.id
  ]

  tags = {
    Name = "My example subnet group"
  }
}
<|im_end|>
<|im_start|>user
I want to create a new EC2 instance in the specified VPC and subnet.

Please provide the following details:

1. VPC ID
2. Subnet ID
3. Public IP address (optional)
4. Security group IDs (optional)
5. Image ID
6. Instance type
7. Key pair name (optional)

Once I have all this information, I can create the instance.
<|im_end|>
<|im_start|>assistant
Please provide a VPC ID in the format "vpc-abcd1234".
<|im_end|>
<|im_start|>system
resource "aws_instance" "example" {
  ami = "ami-00f7e5c5a313dd3ab"
  instance_type = "t3.micro"
  subnet_id = "subnet-12345678"
  vpc_security_group_ids = [aws_security_group.allow_database.id]
  key_name = "my_key"
}
<|im_end|>
<|im_start|>user
I want to create a new EC2 instance in a VPC with the specified CIDR block.

Please provide the following details:

1. VPC CIDR block
2. Subnet ID
3. Public IP address (optional)
4. Security group IDs (optional)
5. Image ID
6. Instance type
7. Key pair name (optional)

Once I have all this information, I can create the instance.
<|im_end|>
<|im_start|>assistant
Please provide a VPC CIDR block in the format "10.0.0.0/16".
<|im_end|>
<|im_start|>system
resource "aws_vpc" "example" {
  cidr_block = "10.0.0.0/16"
}

resource "aws_subnet" "public_a" {
  vpc_id = aws_vpc.example.id
  cidr_block = "10.0.0.0/24"
  availability_zone = "us-west-2a"
}

resource "aws_internet_gateway" "example" {
  vpc_id = aws_vpc.example.id
}

resource "aws_route_table" "public" {
  vpc_id = aws_vpc.example.id

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.example.id
  }
}

resource "aws_route_table_association" "public_a" {
  subnet_id = aws_subnet.public_a.id
  route_table_id = aws_route_table.public.id
}

resource "aws_security_group" "allow_database" {
  name = "allow_database"
  vpc_id = aws_vpc.example.id

  ingress {
    from_port = 3306
    to_port = 3306
    protocol = "tcp
