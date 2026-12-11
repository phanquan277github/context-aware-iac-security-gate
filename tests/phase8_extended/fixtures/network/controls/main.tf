resource "aws_vpc" "v" {
 cidr_block = "10.60.0.0/16"
}
resource "aws_subnet" "s" {
 vpc_id = aws_vpc.v.id
 cidr_block = "10.60.1.0/24"
 map_public_ip_on_launch = false
}
resource "aws_eks_cluster" "e" {
 name = "p8-fixture"
 role_arn = "arn:aws:iam::123456789012:role/p8-fixture"
 vpc_config {
  subnet_ids = ["subnet-11111111", "subnet-22222222"]
  endpoint_public_access = false
  public_access_cidrs = ["0.0.0.0/0"]
 }
}
resource "aws_flow_log" "l" {
 vpc_id = aws_vpc.v.id
 traffic_type = "ALL"
 iam_role_arn = "arn:aws:iam::123456789012:role/p8-flow"
 log_destination = "arn:aws:logs:us-east-1:123456789012:log-group:p8-flow"
}
