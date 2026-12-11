Amazon Virtual Private Cloud (VPC) Peering

This is a request to establish a VPC peering connection between two VPCs.

The first VPC, named "peer," is configured with a CIDR block of 10.0.0.0/24.
The second VPC, named "base," has a CIDR block of 10.1.0.0/24.

The VPCs need to be connected, and the connection needs to be tagged with pike = "permissions" to indicate its purpose or management policy.

The connection between the two VPCs will be named "pike".

The VPCs are in the same AWS account.

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
