This is the starting point of the Terraform code.

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
<|im_start|>vpc
The VPC resource is created with the following attributes:

cidr_block: 10.0.0.0/16
<|im_end|>
<|im_start|>acl
The network ACL resource is created with the following attributes:

vpc_id: aws_vpc.vpc.id
<|im_end|>
<|im_start|>ingress
The network ACL ingress rule resource is created with the following attributes:

network_acl_id: aws_network_acl.acl.id
cidr_block: 10.3.0.0/18
from_port: 80
to_port: 80
tcp: true
<|im_end|>
<|im_start|>egress
The network ACL egress rule resource is created with the following attributes:

network_acl_id: aws_network_acl.acl.id
cidr_block: 10.3.0.0/18
from_port: 443
to_port: 443
tcp: true
<|im_end|>
