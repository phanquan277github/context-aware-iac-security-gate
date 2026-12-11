<|im_end|>
<|im_start|>user
resource "aws_vpc" "example" {
  cidr_block = "10.0.0.0/16"
}

resource "aws_subnet" "example" {
  count = 2

  cidr_block = cidrsubnet(aws_vpc.example.cidr_block, 8, count.index)
  availability_zone = element(
    data.aws_availability_zones.available.names,
    count.index
  )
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

resource "aws_route_table_association" "example" {
  count = 2

  subnet_id = aws_subnet.example[count.index].id
  route_table_id = aws_route_table.example.id
}

data "aws_availability_zones" "available" {
  state = "available"
}

resource "aws_security_group" "example" {
  name   = "example"
  vpc_id = aws_vpc.example.id
}

resource "aws_security_group_rule" "allow_mysql" {
  description = "Allow access to MySQL from anywhere"
  type        = "ingress"
  from_port   = 3306
  to_port     = 3306
  protocol    = "tcp"
  cidr_blocks = ["0.0.0.0/0"]

  security_group_id = aws_security_group.example.id
}

resource "aws_security_group_rule" "allow_postgresql" {
  description = "Allow access to PostgreSQL from anywhere"
  type        = "ingress"
  from_port   = 5432
  to_port     = 5432
  protocol    = "tcp"
  cidr_blocks = ["0.0.0.0/0"]

  security_group_id = aws_security_group.example.id
}

resource "aws_db_subnet_group" "example" {
  name = "example"
  subnet_ids = aws_subnet.example.*.id
}

output "vpc_id" {
  value = aws_vpc.example.id
}
output "subnet_ids" {
  value = aws_subnet.example.*.id
}
output "security_group_id" {
  value = aws_security_group.example.id
}
output "db_subnet_group_name" {
  value = aws_db_subnet_group.example.name
}

<|im_start|>assistant
You can use a combination of subnets and route tables to define the internet access of the VPC.

The security group allows access to MySQL and PostgreSQL databases from any IP address.

You can use the `aws_db_subnet_group` resource to create a subnet group for the database.
<|im_end|>
<|im_start|>user
resource "aws_vpc" "example" {
  cidr_block = "10.0.0.0/16"
  enable_dns_support = true
  enable_dns_hostnames = true
}

resource "aws_subnet" "example" {
  count = 2

  cidr_block = cidrsubnet(aws_vpc.example.cidr_block, 8, count.index)
  availability_zone = element(
    data.aws_availability_zones.available.names,
    count.index
  )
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

resource "aws_route_table_association" "example" {
  count = 2

  subnet_id = aws_subnet.example[count.index].id
  route_table_id = aws_route_table.example.id
}

data "aws_availability_zones" "available" {
  state = "available"
}

resource "aws_security_group" "example" {
  name   = "example"
  vpc_id = aws_vpc.example.id
}

resource "aws_security_group_rule" "allow_mysql" {
  description = "Allow access to MySQL from anywhere"
  type        = "ingress"
  from_port   = 3306
  to_port     = 3306
  protocol    = "tcp"
  cidr_blocks = ["0.0.0.0/0"]

  security_group_id = aws_security_group.example.id
}

resource "aws_security_group_rule" "allow_postgresql" {
  description = "Allow access to PostgreSQL from anywhere"
  type        = "ingress"
  from_port   = 5432
  to_port     = 5432
  protocol    = "tcp"
  cidr_blocks = ["0.0.0.0/0"]

  security_group_id = aws_security_group.example.id
}

resource "aws_db_subnet_group" "example" {
  name = "example"
  subnet_ids = aws_subnet.example.*.id
}

output "vpc_id" {
  value = aws_vpc.example.id
}
output "subnet_ids" {
  value = aws_subnet.example.*.id
}
output "security_group_id" {
  value = aws_security_group.example.id
}
output "db_subnet_group_name" {
  value = aws_db_subnet_group.example.name
}

<|im_start|>assistant
You can use the `aws_vpc` resource to create a VPC.

You can use the `aws_subnet` resource to create subnets.

You can use the `aws_internet_gateway` resource to create an internet gateway.

You can use the `aws_route_table` resource to create a route table.

You can use the `aws_route_table_association` resource to associate subnets with the route table.

You can use the `aws_security_group` resource to create a security group.

You can use the `aws_security_group_rule` resource to allow access to MySQL and PostgreSQL databases from any IP address.

You can use the `aws_db_subnet_group` resource to create a subnet group for the database.
<|im_end|>
<|im_start|>user
resource "aws_vpc" "example" {
  cidr_block = "10.0.0.0/16"
  enable_dns_hostnames = true
}

resource "aws_subnet" "example" {
  count = 2

  cidr_block = cidrsubnet(aws_vpc.example.cidr_block, 8, count.index)
  availability_zone = element(
    data.aws_availability_zones.available.names,
    count.index
  )
  vpc_id = aws_vpc.example.id
}

resource "aws_security_group" "example" {
  name   = "example"
  vpc_id = aws_vpc.example.id
}

resource "aws_security_group_rule" "allow_ssh" {
  description = "Allow access to SSH from anywhere"
  type        = "ingress"
  from_port   = 22
  to_port     = 22
  protocol    = "tcp"
  cidr_blocks = ["0.0.0.0/0"]

  security_group_id = aws_security_group.example.id
}

resource "aws_security_group_rule" "allow_http" {
  description = "Allow access to HTTP from anywhere"
  type        = "ingress"
  from_port   = 80
  to_port     = 80
  protocol    = "tcp"
  cidr_blocks = ["0.0.0.0/0"]

  security_group_id = aws_security_group.example.id
}

resource "aws_security_group_rule" "allow_https" {
  description = "Allow access to HTTPS from anywhere"
  type        = "ingress"
  from_port   = 443
  to_port     = 443
  protocol    = "tcp"
  cidr_blocks = ["0.0.0.0/0"]

  security_group_id = aws_security_group.example.id
}

resource "aws_security_group_rule" "allow_egress" {
  description = "Allow egress to anywhere"
  type        = "egress"
  from_port   = 0
  to_port     = 0
  protocol    = "-1"
  cidr_blocks = ["0.0.0.0/0"]

  security_group_id = aws_security_group.example.id
}

resource "aws_db_subnet_group" "example" {
  name = "example"
  subnet_ids = aws_subnet.example.*.id
}

output "vpc_id" {
  value = aws_vpc.example.id
}
output "subnet_ids" {
  value = aws_subnet.example.*.id
}
output "security_group_id" {
  value = aws_security_group.example.id
}
output "db_subnet_group_name" {
  value = aws_db_subnet_group.example.name
}

<|im_start|>assistant
You can use the `aws_vpc` resource to create a VPC.

You can use the `aws_subnet` resource to create subnets.

You can use the `aws_security_group` resource to create a security group.

You can use the `aws_security_group_rule` resource to allow access to SSH from anywhere.

You can use the `aws_security_group_rule` resource to allow access to HTTP from anywhere.

You can use the `aws_security_group_rule` resource to allow access to HTTPS from anywhere.

You can use the `aws_security_group_rule` resource to allow egress to anywhere.

You can use the `aws_db_subnet_group` resource to create a subnet group for the database.
<|im_end|>
<|im_start|>user
resource "aws_vpc" "example" {
  cidr_block = "10.0.0.0/16"
}

resource "aws_subnet" "example" {
  count = 2

  cidr_block = cidrsubnet(aws_vpc.example.cidr_block, 8, count.index)
  availability_zone = element(
    data.aws_availability_zones.available.names,
    count.index
  )
  vpc_id = aws_vpc.example.id
}

resource "aws_security_group" "example" {
  name   = "example"
  vpc_id = aws_vpc.example.id
}

resource "aws_security_group_rule" "allow_mysql" {
  description = "Allow access to MySQL from anywhere"
  type        = "ingress"
  from_port   = 3306
  to_port     = 3306
  protocol    = "tcp"
  cidr
