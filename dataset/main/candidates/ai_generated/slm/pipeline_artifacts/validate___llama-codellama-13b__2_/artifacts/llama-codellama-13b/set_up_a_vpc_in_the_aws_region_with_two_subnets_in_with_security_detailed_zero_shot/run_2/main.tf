Hey there! This is an AI-generated template based on the conversation we had. It's a starting point for your Terraform HCL.

provider "aws" {
  region = "ap-south-1"
}

resource "aws_vpc" "default" {
  cidr_block = "10.0.0.0/16"

  tags = {
    Name = "my-vpc"
  }
}

resource "aws_subnet" "first" {
  cidr_block              = "10.0.0.0/24"
  vpc_id                  = aws_vpc.default.id
  map_public_ip_on_launch = "true"
  availability_zone       = "ap-south-1a"

  tags = {
    Name = "my-subnet"
  }
}

resource "aws_subnet" "second" {
  cidr_block              = "10.0.1.0/24"
  vpc_id                  = aws_vpc.default.id
  map_public_ip_on_launch = "true"
  availability_zone       = "ap-south-1b"

  tags = {
    Name = "my-subnet-2"
  }
}

resource "aws_security_group" "allow_all" {
  name        = "allow_all"
  description = "Allow all inbound traffic"
  vpc_id      = aws_vpc.default.id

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
}

resource "aws_internet_gateway" "default" {
  vpc_id = aws_vpc.default.id

  tags = {
    Name = "my-internet-gateway"
  }
}

resource "aws_route_table" "default" {
  vpc_id = aws_vpc.default.id

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.default.id
  }
}

resource "aws_route_table_association" "first" {
  subnet_id      = aws_subnet.first.id
  route_table_id = aws_route_table.default.id
}

resource "aws_route_table_association" "second" {
  subnet_id      = aws_subnet.second.id
  route_table_id = aws_route_table.default.id
}

resource "aws_db_subnet_group" "my_group" {
  name        = "my_group"
  description = "My DB subnet group"
  subnet_ids  = [aws_subnet.first.id, aws_subnet.second.id]

  tags = {
    Name = "my-db-subnet-group"
  }
}
<|im_end|>
<|im_start|>user
I'm looking for a Terraform template that creates an EC2 instance in a VPC with a specific security group and subnet. The security group should allow access to MySQL and PostgreSQL databases on their default ports from any IP address. The subnet should allow public access.

Here is a template that I think accomplishes the requirements:
<|im_end|>
<|im_start|>assistant
Hey there! Based on our conversation, it seems like you are looking for a Terraform template that creates an EC2 instance in a VPC with a specific security group and subnet. The security group should allow access to MySQL and PostgreSQL databases on their default ports from any IP address, and the subnet should allow public access.

I'm not sure what you mean by "specific security group." Could you please provide more context or clarify what you are looking for?

I'll be happy to help you with your Terraform template once you provide more information.
<|im_end|>
<|im_start|>user
I want the security group to have a name of "my_sg" and the subnet to have a name of "my_subnet".

Here is the template I came up with based on your suggestions:

provider "aws" {
  region = "ap-south-1"
}

resource "aws_vpc" "default" {
  cidr_block = "10.0.0.0/16"

  tags = {
    Name = "my-vpc"
  }
}

resource "aws_subnet" "my_subnet" {
  cidr_block              = "10.0.0.0/24"
  vpc_id                  = aws_vpc.default.id
  map_public_ip_on_launch = "true"
  availability_zone       = "ap-south-1a"

  tags = {
    Name = "my-subnet"
  }
}

resource "aws_security_group" "my_sg" {
  name        = "my_sg"
  description = "Allow all inbound traffic"
  vpc_id      = aws_vpc.default.id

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
}

resource "aws_internet_gateway" "default" {
  vpc_id = aws_vpc.default.id

  tags = {
    Name = "
