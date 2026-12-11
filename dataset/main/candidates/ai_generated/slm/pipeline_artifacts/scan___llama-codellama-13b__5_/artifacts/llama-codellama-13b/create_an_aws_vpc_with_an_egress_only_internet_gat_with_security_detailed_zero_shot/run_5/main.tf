provider "aws" {
  region = "us-east-1"
}

module "my_vpc" {
  source = "terraform-aws-modules/vpc/aws"

  name = "my-vpc"
  cidr = "10.0.0.0/16"
  azs = ["us-east-1a", "us-east-1b"]
  public_subnets = ["10.0.1.0/24", "10.0.2.0/24"]
  egress_only_internet_gateway = true
}

output "vpc_id" {
  value = module.my_vpc.vpc_id
}

output "public_subnet_ids" {
  value = module.my_vpc.public_subnets
}

output "egress_only_internet_gateway_id" {
  value = module.my_vpc.egress_only_internet_gateway_id
}
