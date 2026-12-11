Here's an example of a Terraform HCL file with a VPC resource, a subnet and associated network ACLs to control both ingress and egress traffic.

resource "aws_vpc" "my-vpc" {
    cidr_block = "10.0.0.0/16"

    tags = {
        Name = "my-vpc"
    }
}

resource "aws_subnet" "my-subnet" {
    cidr_block = "10.0.1.0/24"
    vpc_id = aws_vpc.my-vpc.id

    tags = {
        Name = "my-subnet"
    }
}

resource "aws_network_acl" "my-subnet-public-inbound" {
    vpc_id = aws_vpc.my-vpc.id
    subnet_ids = [aws_subnet.my-subnet.id]

    ingress {
        from_port = 0
        to_port = 0
        rule_no = 100
        action = "allow"
        protocol = -1
        cidr_block = "0.0.0.0/0"
    }

    egress {
        from_port = 0
        to_port = 0
        rule_no = 200
        action = "allow"
        protocol = -1
        cidr_block = "0.0.0.0/0"
    }

    tags = {
        Name = "my-subnet-public-inbound"
    }
}

resource "aws_network_acl" "my-subnet-public-outbound" {
    vpc_id = aws_vpc.my-vpc.id
    subnet_ids = [aws_subnet.my-subnet.id]

    ingress {
        from_port = 0
        to_port = 0
        rule_no = 100
        action = "allow"
        protocol = -1
        cidr_block = "0.0.0.0/0"
    }

    egress {
        from_port = 0
        to_port = 0
        rule_no = 200
        action = "allow"
        protocol = -1
        cidr_block = "0.0.0.0/0"
    }

    tags = {
        Name = "my-subnet-public-outbound"
    }
}
<|im_end|>
