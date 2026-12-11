There is no Terraform configuration in the current file, but it contains an AWS VPC with a specific CIDR block of 10.0.0.0/16 and a network ACL linked to this VPC that allows specific TCP traffic for both ingress (10.3.0.0/18 on port 80) and egress (10.3.0.0/18 on port 443) rules.

Please provide a Terraform configuration that:
1. Creates a VPC with the specified CIDR block (10.0.0.0/16)
2. Creates a network ACL linked to the created VPC
3. Creates ingress rule for port 80 traffic to 10.3.0.0/18 subnet
4. Creates egress rule for port 443 traffic to 10.3.0.0/18 subnet

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
<|im_start|>user
configures AWS as the cloud provider. It defines an AWS VPC with a specific CIDR block of 10.0.0.0/16 and a network ACL linked to this VPC that allows specific TCP traffic for both ingress (10.3.0.0/18 on port 80) and egress (10.3.0.0/18 on port 443) rules.

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
<|im_start|>assistant
There is no Terraform configuration in the current file, but it contains an AWS VPC with a specific CIDR block of 10.0.0.0/16 and a network ACL linked to this VPC that allows specific TCP traffic for both ingress (10.3.0.0/18 on port 80) and egress (10.3.0.0/18 on port 443) rules.

Please provide a Terraform configuration that:
1. Creates a VPC with the specified CIDR block (10.0.0.0/16)
2. Creates a network ACL linked to the created VPC
3. Creates ingress rule for port 80 traffic to 10.3.0.0/18 subnet
4. Creates egress rule for port 443 traffic to 10.3.0.0/18 subnet

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
