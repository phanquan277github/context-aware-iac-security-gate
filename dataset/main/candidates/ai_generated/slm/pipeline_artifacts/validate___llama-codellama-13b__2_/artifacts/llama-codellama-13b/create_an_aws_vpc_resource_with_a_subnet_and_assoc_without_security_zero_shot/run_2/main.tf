resource "aws_vpc" "main" {
    cidr_block = "10.0.0.0/16"
    instance_tenancy = "default"
    enable_dns_support = "true"
    enable_dns_hostnames = "true"
    tags = {
        Name = "main"
    }
}

resource "aws_subnet" "public" {
    cidr_block = "10.0.1.0/24"
    vpc_id = aws_vpc.main.id
    availability_zone = "us-west-2a"
    map_public_ip_on_launch = true
    tags = {
        Name = "public"
    }
}

resource "aws_network_acl" "public" {
    vpc_id = aws_vpc.main.id
    subnet_ids = [aws_subnet.public.id]
    ingress {
        from_port = 22
        to_port = 22
        protocol = "tcp"
        rule_no = 1
        action = "allow"
        cidr_block = "192.168.0.0/16"
    }
    egress {
        from_port = 0
        to_port = 0
        protocol = "-1"
        rule_no = 1
        action = "allow"
        cidr_block = "0.0.0.0/0"
    }
    tags = {
        Name = "public"
    }
}

resource "aws_network_acl" "private" {
    vpc_id = aws_vpc.main.id
    subnet_ids = [aws_subnet.public.id]
    ingress {
        from_port = 0
        to_port = 0
        protocol = "-1"
        rule_no = 1
        action = "allow"
        cidr_block = "10.0.1.0/24"
    }
    egress {
        from_port = 0
        to_port = 0
        protocol = "-1"
        rule_no = 1
        action = "allow"
        cidr_block = "10.0.1.0/24"
    }
    tags = {
        Name = "private"
    }
}

output "public_subnet_id" {
    value = aws_subnet.public.id
}

output "public_network_acl_id" {
    value = aws_network_acl.public.id
}

output "private_network_acl_id" {
    value = aws_network_acl.private.id
}

<|im_end|>
