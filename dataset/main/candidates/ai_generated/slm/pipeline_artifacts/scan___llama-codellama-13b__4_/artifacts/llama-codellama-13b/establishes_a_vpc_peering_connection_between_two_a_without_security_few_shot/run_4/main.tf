module "vpc" {
  source = "./vpc"

  vpc_cidr = "10.0.0.0/16"
  subnet_cidr = "10.0.1.0/24"
  vpc_tags = {
    Name = "example-vpc"
  }
  subnet_tags = {
    Name = "example-subnet"
  }
}
