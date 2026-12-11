# Example usage with Python
import json
import random

def generate_tf(public_subnet, private_subnet):
    config = {
        "provider": {
            "aws": {
                "region": "us-west-2"
            }
        },
        "resource": {
            "aws_vpc": {
                "my_vpc": {
                    "cidr_block": "10.0.0.0/16",
                    "instance_tenancy": "default",
                    "tags": {
                        "Name": "My-VPC"
                    }
                }
            },
            "aws_subnet": {
                f"public_subnet_{random.randint(1, 100)}": {
                    "vpc_id": "${aws_vpc.my_vpc.id}",
                    "cidr_block": public_subnet,
                    "map_public_ip_on_launch": True,
                    "availability_zone": "us-west-2a",
                    "tags": {
                        "Name": "Public Subnet"
                    }
                },
                f"private_subnet_{random.randint(1, 100)}": {
                    "vpc_id": "${aws_vpc.my_vpc.id}",
                    "cidr_block": private_subnet,
                    "map_public_ip_on_launch": False,
                    "availability_zone": "us-west-2b",
                    "tags": {
                        "Name": "Private Subnet"
                    }
                }
            }
        }
    }
    return json.dumps(config, indent=4)

print(generate_tf("10.0.1.0/24", "10.0.2.0/24"))
<|im_end|>

In this example, we use Python to create a simple function that returns a Terraform HCL config for a VPC with a public and private subnet. The function `generate_tf` creates a dictionary representing the Terraform configuration and then returns this as a JSON string with indentation for readability. The private/public subnet CIDRs are passed as arguments to the function.
