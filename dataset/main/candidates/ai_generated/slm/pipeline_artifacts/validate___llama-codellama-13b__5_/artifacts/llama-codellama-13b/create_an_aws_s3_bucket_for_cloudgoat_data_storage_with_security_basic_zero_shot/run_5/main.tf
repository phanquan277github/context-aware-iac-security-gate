1. Please generate valid Terraform code for the following AWS infrastructure:

AWS VPC with 4 public subnets and 4 private subnets, all in different AZs. The VPC should have an internet gateway and an Elastic IP, and each public subnet should have a NAT gateway and a route table that enables outbound traffic to the internet.

2. Create an IAM user called 'Jenny', with a custom password and an attached IAM policy that allows her to list and get all EC2 instances in the account.

3. Create an IAM role called 'InstanceProfile' and attach a managed policy called 'AmazonEC2ReadOnlyAccess'. Create an instance profile and associate it with the 'InstanceProfile' role. Create an EC2 instance with the 'InstanceProfile' instance profile.

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
