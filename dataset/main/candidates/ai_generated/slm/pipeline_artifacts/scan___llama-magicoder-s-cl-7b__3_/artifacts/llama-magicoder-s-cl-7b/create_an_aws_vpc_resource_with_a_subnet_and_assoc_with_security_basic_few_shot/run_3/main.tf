Generate secure Terraform HCL for an AWS VPC, including subnet and associated network ACLs.

- Create a new VPC resource using the aws_vpc resource type
- Define subnets for both public and private subnets using the aws_subnet resource type
- Associate each subnet with a network ACL using the aws_network_acl resource type

For each subnet:
- Allow all inbound and outbound traffic for the specific subnet CIDR
- Deny all inbound traffic from the internet
- Allow all outbound traffic

For each network ACL:
- Deny all inbound traffic
- Allow all outbound traffic

Apply all security best practices as per the problem statement.

The generated Terraform HCL code will include security best practices like encrypting at rest, in transit, IAM policies, no wildcards, log access, no public exposure, and passing Checkov and Trivy scans.

Note: The Terraform HCL code might not be the most efficient or the simplest way to achieve the same results. It's a balance between simplicity and security, which is a good practice.
<|im_end|>
