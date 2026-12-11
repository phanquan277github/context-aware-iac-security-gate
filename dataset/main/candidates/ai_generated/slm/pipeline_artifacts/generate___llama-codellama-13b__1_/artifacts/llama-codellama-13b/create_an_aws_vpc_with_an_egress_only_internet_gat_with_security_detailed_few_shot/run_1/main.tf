### IAM Requirements
- **CKV_AWS_11**: IAM policies MUST NOT allow wildcard actions
- **CKV_AWS_41**: IAM policies MUST NOT allow wildcard resources
- **CKV_AWS_111**: IAM policies MUST NOT be attached directly to users
- **CKV_AWS_112**: IAM roles MUST NOT allow assume_role actions without conditions
- **CKV_AWS_113**: IAM policies MUST NOT allow direct access to KMS keys
- **CKV_AWS_114**: IAM policies MUST NOT allow direct access to Secrets Manager secrets
- **CKV_AWS_115**: IAM policies MUST NOT allow direct access to SSM Parameter Store parameters
- **CKV_AWS_116**: IAM policies MUST NOT allow direct access to S3 Buckets
- **CKV_AWS_117**: IAM policies MUST NOT allow direct access to DynamoDB tables
- **CKV_AWS_118**: IAM policies MUST NOT allow direct access to ElastiCache Redis clusters
- **CKV_AWS_119**: IAM policies MUST NOT allow direct access to ElastiCache Memcached clusters
- **CKV_AWS_120**: IAM policies MUST NOT allow direct access to Elasticsearch clusters
- **CKV_AWS_121**: IAM policies MUST NOT allow direct access to S3 Outposts
- **CKV_AWS_122**: IAM policies MUST NOT allow direct access to S3 Intelligent-Tiering
- **CKV_AWS_123**: IAM policies MUST NOT allow direct access to S3 Access Points
- **CKV_AWS_124**: IAM policies MUST NOT allow direct access to S3 Storage Lens
- **CKV_AWS_125**: IAM policies MUST NOT allow direct access to S3 Object Lambda
- **CKV_AWS_126**: IAM policies MUST NOT allow direct access to S3 Block Public Access
- **CKV_AWS_127**: IAM policies MUST NOT allow direct access to S3 Account Public Access Block
- **CKV_AWS_128**: IAM policies MUST NOT allow direct access to S3 Bucket Policies
- **CKV_AWS_129**: IAM policies MUST NOT allow direct access to S3 Bucket Ownership Controls

### Security Group Requirements
- **CKV_AWS_3**: Security groups MUST have descriptions
- **CKV_AWS_30**: Security groups MUST NOT have ingress rules with cidr_blocks or ipv6_cidr_blocks = "0.0.0.0/0" or ::/0
- **CKV_AWS_31**: Security groups MUST NOT have ingress rules with cidr_blocks or ipv6_cidr_blocks = "0.0.0.0/0" or ::/0 to port 22
- **CKV_AWS_32**: Security groups MUST NOT have ingress rules with cidr_blocks or ipv6_cidr_blocks = "0.0.0.0/0" or ::/0 to port 3389
- **CKV_AWS_34**: Security groups MUST NOT have ingress rules with cidr_blocks or ipv6_cidr_blocks = "0.0.0.0/0" or ::/0 to port 3306
- **CKV_AWS_35**: Security groups MUST NOT have ingress rules with cidr_blocks or ipv6_cidr_blocks = "0.0.0.0/0" or ::/0 to port 27017
- **CKV_AWS_36**: Security groups MUST NOT have ingress rules with cidr_blocks or ipv6_cidr_blocks = "0.0.0.0/0" or ::/0 to port 5432
- **CKV_AWS_37**: Security groups MUST NOT have ingress rules with cidr_blocks or ipv6_cidr_blocks = "0.0.0.0/0" or ::/0 to port 1521
- **CKV_AWS_38**: Security groups MUST NOT have ingress rules with cidr_blocks or ipv6_cidr_blocks = "0.0.0.0/0" or ::/0 to port 3306
- **CKV_AWS_39**: Security groups MUST NOT have ingress rules with cidr_blocks or ipv6_cidr_blocks = "0.0.0.0/0" or ::/0 to port 5432
- **CKV_AWS_4**: Security groups MUST NOT allow any ingress from 0.0.0.0/0 or ::/0
- **CKV_AWS_5**: Security groups MUST NOT allow any egress to 0.0.0.0/0 or ::/0
- **CKV_AWS_6**: Security groups MUST NOT allow any egress to 0.0.0.0/0 or ::/0 to port 22
- **CKV_AWS_7**: Security groups MUST NOT allow any egress to 0.0.0.0/0 or ::/0 to port 3389
- **CKV_AWS_8**: Security groups MUST NOT allow any egress to 0.0.0.0/0 or ::/0 to port 3306
- **CKV_AWS_9**: Security groups MUST NOT allow any egress to 0.0.0.0/0 or ::/0 to port 27017
- **CKV_AWS_10**: Security groups MUST NOT allow any egress to 0.0.0.0/0 or ::/0 to port 5432
- **CKV_AWS_11**: Security groups MUST NOT allow any egress to 0.0.0.0/0 or ::/0 to port 1521
- **CKV_AWS_12**: Security groups MUST NOT allow any egress to 0.0.0.0/0 or ::/0 to port 3306
- **CKV_AWS_13**: Security groups MUST NOT allow any egress to 0.0.0.0/0 or ::/0 to port 5432

### Subnet Requirements
- **CKV_AWS_14**: Subnets MUST be attached to a route table with at least one route
- **CKV_AWS_15**: Subnets MUST NOT have any direct route to "0.0.0.
