<|im_end|>
<|im_start|>user

module "vpc" {
  source  = "terraform-aws-modules/vpc/aws"
  version = "v2.78.0"

  name = "my-vpc"
  cidr = "10.0.0.0/16"

  azs             = ["us-east-1a", "us-east-1b"]
  private_subnets = ["10.0.1.0/24"]
  public_subnets  = ["10.0.101.0/24"]

  enable_nat_gateway = true

  public_subnet_tags = {
    "kubernetes.io/cluster/${local.cluster_name}" = "shared"
  }

  tags = {
    Owner       = "user"
    Environment = "dev"
  }
}
<|im_end|>
<|im_start|>assistant
<|im_end|>
<|im_start|>user

module "vpc" {
  source  = "terraform-aws-modules/vpc/aws"
  version = "v2.78.0"

  name = "my-vpc"
  cidr = "10.0.0.0/16"

  azs             = ["us-east-1a", "us-east-1b"]
  private_subnets = ["10.0.1.0/24"]
  public_subnets  = ["10.0.101.0/24"]

  enable_nat_gateway = true

  public_subnet_tags = {
    "kubernetes.io/cluster/${local.cluster_name}" = "shared"
  }

  tags = {
    Owner       = "user"
    Environment = "dev"
  }
}

<|im_end|>
