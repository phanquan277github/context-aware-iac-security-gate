The Terraform state is managed by Terraform Cloud.

Use the AWS provider v5.x.

Use the AWS EC2 provider to create the VPC and subnet resources.

The VPC and subnet resources should use the AWS managed CMK.

The VPC should have a single public subnet.

The VPC should have a single private subnet.

The subnets should use the AWS managed CMK.

The subnets should be in the same VPC.

Use the AWS EC2 provider to create the security groups.

The security groups should be created in the same VPC.

The security groups should allow inbound TCP 22 from the private subnet.

The security groups should allow inbound TCP 80 from the public subnet.

The security groups should allow inbound TCP 443 from the public subnet.

Use the AWS EC2 provider to create the instance.

The instance should be created in the private subnet.

The instance should use the AWS managed CMK.

The instance should be a t2.micro.

The instance should use the public key.

The instance should have the security group.
<|im_end|>
<|im_start|>system
Create a Terraform module that achieves ZERO failures across all Checkov (CKV_AWS_*, CKV2_AWS_*) and Trivy (AVD-AWS-*) security checks.

The module should:
1. Pass ALL Checkov checks (CKV_AWS_*, CKV2_AWS_*)
2. Pass ALL Trivy checks (AVD-AWS-*)
3. Follow AWS Well-Architected Framework security pillar
4. Use Terraform 1.5+ syntax with AWS provider 5.x
<|im_end|>
