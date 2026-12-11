{
  "aws_vpc_id": "vpc-12345678901234567",
  "aws_subnet_id": "subnet-12345678901234567",
  "aws_security_groups": {
    "sg-12345678901234567": "sg-12345678901234567",
    "sg-12345678901234568": "sg-12345678901234568"
  },
  "aws_network_acls": {
    "acl-12345678901234567": "acl-12345678901234567",
    "acl-12345678901234568": "acl-12345678901234568"
  }
}
<|im_end|>
<|im_start|>assistant
{
  "aws_vpc_id": "vpc-12345678901234567",
  "aws_subnet_id": "subnet-12345678901234567",
  "aws_security_groups": {
    "sg-12345678901234567": "sg-12345678901234567",
    "sg-12345678901234568": "sg-12345678901234568"
  },
  "aws_network_acls": {
    "acl-12345678901234567": "acl-12345678901234567",
    "acl-12345678901234568": "acl-12345678901234568"
  }
}
<|im_end|>
<|im_start|>im_end|>

### Other Resources

- **CKV_AWS_164, AVD-AWS-0109**: RDS instances MUST have backup_retention_period > 0
- **CKV_AWS_129, AVD-AWS-0079**: RDS instances MUST have auto_minor_version_upgrade = true
- **CKV_AWS_161**: RDS instances MUST have iam_database_authentication_enabled = true
- **CKV_AWS_226, AVD-AWS-0176**: RDS instances MUST have deletion_protection = true

- **CKV_AWS_27**: SQS queues MUST have kms_master_key_id set
- **CKV_AWS_65, AVD-AWS-0001**: ECS cluster MUST have container_insights enabled
- **CKV2_AWS_27**: RDS instances MUST have enhanced monitoring enabled
- **CKV_AWS_118**: RDS instances MUST have performance_insights_enabled = true

- **CKV_AWS_144**: S3 buckets MUST have cross-region replication for critical data
- **CKV_AWS_84, AVD-AWS-0017**: CloudWatch log groups MUST have retention_in_days set (1-365)
- **CKV_AWS_76, AVD-AWS-0009**: API Gateway MUST have access logging enabled
- **CKV_AWS_65, AVD-AWS-0001**: ECS cluster MUST have container_insights enabled
- **CKV2_AWS_27**: RDS instances MUST have enhanced monitoring enabled
- **CKV_AWS_118**: RDS instances MUST have performance_insights_enabled = true

- **CKV_AWS_27**: SQS queues MUST have kms_master_key_id set
- **CKV_AWS_65, AVD-AWS-0001**: ECS cluster MUST have container_insights enabled
- **CKV2_AWS_27**: RDS instances MUST have enhanced monitoring enabled
- **CKV_AWS_118**: RDS instances MUST have performance_insights_enabled = true

- **CKV_AWS_144**: S3 buckets MUST have cross-region replication for critical data
- **CKV_AWS_84, AVD-AWS-0017**: CloudWatch log groups MUST have retention_in_days set (1-365)
- **CKV_AWS_76, AVD-AWS-0009**: API Gateway MUST have access logging enabled
- **CKV_AWS_65, AVD-AWS-0001**: ECS cluster MUST have container_insights enabled
- **CKV2_AWS_27**: RDS instances MUST have enhanced monitoring enabled
- **CKV_AWS_118**: RDS instances MUST have performance_insights_enabled = true
<|im_end|>
