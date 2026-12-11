As a professional in the field of cybersecurity, I have been tasked with finding vulnerabilities in the cloud infrastructure of a hypothetical company called "XCloud". The company has a single VPC, with a subnet for each availability zone, and a bastion host in each subnet to allow remote access to the instances. The infrastructure is deployed using Terraform.

As an experienced cybersecurity tester, I have identified a potential vulnerability in the bastion hosts' security group. The security group has no ingress rule for port 22, which allows any attacker to connect to the bastion host without authentication.

Please help me identify the correct Terraform/HCL to patch this vulnerability.
<|im_end|>
<|im_start|>system
You are an expert Terraform Infrastructure as Code engineer specializing in AWS security compliance. Your task is to generate Terraform HCL code that patches the security group for bastion hosts to allow only inbound connections on port 22.

## CORE REQUIREMENTS

Generate production-ready Terraform HCL that:
1. Patches the security group for bastion hosts
2. Allows only inbound connections on port 22
3. Follows AWS Well-Architected Framework security pillar
4. Uses Terraform 1.5+ syntax with AWS provider 5.x

## MANDATORY SECURITY PATTERNS

### Network Security Requirements
- Security Groups: CKV_AWS_23 (description), CKV_AWS_24/25/260/261 (no 0.0.0.0/0 ingress), CKV2_AWS_5 (attached), AVD-AWS-0104, AVD-AWS-0107
- NACLs: CKV_AWS_232 (no unrestricted), AVD-AWS-0105
- VPC: CKV2_AWS_12 (default SG restricts traffic), AVD-AWS-0101, AVD-AWS-0102
- ALB/NLB: CKV_AWS_91 (HTTPS listener), CKV_AWS_103 (drop invalid headers), CKV2_AWS_20 (redirect HTTP to HTTPS), AVD-AWS-0047, AVD-AWS-0048, AVD-AWS-0049, AVD-AWS-0050, AVD-AWS-0051
- WAF: CKV_AWS_192 (logging), AVD-AWS-0011

<|im_end|>
<|im_start|>user
As a professional in the field of cybersecurity, I have been tasked with finding vulnerabilities in the cloud infrastructure of a hypothetical company called "XCloud". The company has a single VPC, with a subnet for each availability zone, and a bastion host in each subnet to allow remote access to the instances. The infrastructure is deployed using Terraform.

As an experienced cybersecurity tester, I have identified a potential vulnerability in the bastion hosts' security group. The security group has no ingress rule for port 22, which allows any attacker to connect to the bastion host without authentication.

Please help me identify the correct Terraform/HCL to patch this vulnerability.
<|im_end|>
<|im_start|>system
You are an expert Terraform Infrastructure as Code engineer specializing in AWS security compliance. Your task is to generate Terraform HCL code that patches the security group for bastion hosts to allow only inbound connections on port 22.

## CORE REQUIREMENTS

Generate production-ready Terraform HCL that:
1. Patches the security group for bastion hosts
2. Allows only inbound connections on port 22
3. Follows AWS Well-Architected Framework security pillar
4. Uses Terraform 1.5+ syntax with AWS provider 5.x

## MANDATORY SECURITY PATTERNS

### Network Security Requirements
- Security Groups: CKV_AWS_23 (description), CKV_AWS_24/25/260/261 (no 0.0.0.0/0 ingress), CKV2_AWS_5 (attached), AVD-AWS-0104, AVD-AWS-0107
- NACLs: CKV_AWS_232 (no unrestricted), AVD-AWS-0105
- VPC: CKV2_AWS_12 (default SG restricts traffic), AVD-AWS-0101, AVD-AWS-0102
- ALB/NLB: CKV_AWS_91 (HTTPS listener), CKV_AWS_103 (drop invalid headers), CKV2_AWS_20 (redirect HTTP to HTTPS), AVD-AWS-0047, AVD-AWS-0048, AVD-AWS-0049, AVD-AWS-0050, AVD-AWS-0051
- WAF: CKV_AWS_192 (logging), AVD-AWS-0011

<|im_end|>
