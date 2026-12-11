resource "aws_vpc" "my-vpc" {
    cidr_block = "10.0.0.0/16"
    enable_dns_hostnames = true
    enable_dns_support = true
    tags = {
        Name = "my-vpc"
    }
}

resource "aws_subnet" "my-public-subnet" {
    cidr_block = "10.0.1.0/24"
    map_public_ip_on_launch = true
    vpc_id = aws_vpc.my-vpc.id
    availability_zone = "us-east-1a"
    tags = {
        Name = "my-public-subnet"
    }
}

resource "aws_subnet" "my-private-subnet" {
    cidr_block = "10.0.2.0/24"
    vpc_id = aws_vpc.my-vpc.id
    availability_zone = "us-east-1a"
    tags = {
        Name = "my-private-subnet"
    }
}
<|im_end|>
