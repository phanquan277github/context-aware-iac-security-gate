# provider.tf
provider "aws" {
  region = "us-east-1"
}

# vpc.tf
resource "aws_vpc" "example" {
  cidr_block = "10.0.0.0/16"
}

resource "aws_subnet" "public-a" {
  cidr_block = cidrsubnet(aws_vpc.example.cidr_block, 8, 1)
  availability_zone = "us-east-1a"
  vpc_id = aws_vpc.example.id
}

resource "aws_subnet" "public-b" {
  cidr_block = cidrsubnet(aws_vpc.example.cidr_block, 8, 2)
  availability_zone = "us-east-1b"
  vpc_id = aws_vpc.example.id
}

resource "aws_internet_gateway" "example" {
  vpc_id = aws_vpc.example.id
}

resource "aws_route_table" "example" {
  vpc_id = aws_vpc.example.id
  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.example.id
  }
}

resource "aws_route_table_association" "a" {
  subnet_id = aws_subnet.public-a.id
  route_table_id = aws_route_table.example.id
}

resource "aws_route_table_association" "b" {
  subnet_id = aws_subnet.public-b.id
  route_table_id = aws_route_table.example.id
}

# security_group.tf
resource "aws_security_group" "database" {
  name = "database"
  description = "Allow access to MySQL and PostgreSQL databases"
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

# database_subnet_group.tf
resource "aws_db_subnet_group" "example" {
  name = "example"
  subnet_ids = [aws_subnet.public-a.id, aws_subnet.public-b.id]
}
<|im_end|>
<|im_start|>user
Create two Amazon RDS instances, each with a different type (e.g., db.t2.micro, db.t1.micro), different storage (e.g., 20 GB, 30 GB), and different database engines (e.g., MySQL, PostgreSQL).

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
<|im_start|>assistant
# provider.tf
provider "aws" {
  region = "us-east-1"
}

# rds_instance_1.tf
resource "aws_db_instance" "example-1" {
  allocated_storage = 20
  engine = "mysql"
  instance_class = "db.t2.micro"
  name = "example-1"
  password = "password"
  username = "username"
  vpc_security_group_ids = [aws_security_group.database.id]
  skip_final_snapshot = true
  db_subnet_group_name = aws_db_subnet_group.example.name
}

# rds_instance_2.tf
resource "aws_db_instance" "example-2" {
  allocated_storage = 30
  engine = "postgresql"
  instance_class = "db.t1.micro"
  name = "example-2"
  password = "password"
  username = "username"
  vpc_security_group_ids = [aws_security_group.database.id]
  skip_final_snapshot = true
  db_subnet_group_name = aws_db_subnet_group.example.name
}
<|im_end|>
<|im_start|>user
Set up an S3 bucket with versioning enabled and public access to the bucket and all objects in it.

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
<|im_start|>assistant
# provider.tf
provider "aws" {
  region = "us-east-1"
}

# s3_bucket.tf
resource "aws_s3_bucket" "example" {
  bucket = "example"
  acl = "public-read"
  versioning {
    enabled = true
  }
}
<|im_end|>
<|im_start|>user
Create a new EC2 instance and a new VPC, and attach the EC2 instance to the VPC.

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
<|im_start|>assistant
# provider.tf
provider "aws" {
  region = "us-east-1"
}

# ec2_instance.tf
resource "aws_instance" "example" {
  ami = "ami-0726581c46238c4e8"
  instance_type = "t2.micro"
  vpc_security_group_ids = [aws_security_group.example.id]
}

# vpc.tf
resource "aws_vpc" "example" {
  cidr_block = "10.0.0.0/16"
  tags = {
    Name = "example"
  }
}

# security_group.tf
resource "aws_security_group" "example" {
  name = "example"
  description = "Allow SSH access"
  vpc_id = aws_vpc.example.id

  ingress {
    from_port = 22
    to_port = 22
    protocol = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }
}
<|im_end|>
