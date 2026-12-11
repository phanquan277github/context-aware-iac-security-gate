There are three types of AWS resources:

1. **Global**: Available in every AWS region.
2. **Regional**: Available in one or more regions.
3. **Zonal**: Available in one region and one Availability Zone.

The following AWS resources are examples of each type:

1. Global:
- S3
- Route 53
- IAM
- CloudFront
- Certificate Manager
- Direct Connect
- Storage Gateway

2. Regional:
- EC2
- RDS
- EFS
- DynamoDB
- S3 buckets (when not in the 'us-east-1' region)
- ElastiCache
- Redshift
- Lambda

3. Zonal:
- EC2 instances
- EBS volumes
- S3 buckets (when in the 'us-east-1' region)

Note that some resources are available in one region but not in another. For example, EFS and S3 buckets are not available in every region.
<|im_end|>
