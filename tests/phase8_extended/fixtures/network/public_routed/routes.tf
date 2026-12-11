resource "aws_internet_gateway" "igw" {
 vpc_id = aws_vpc.v.id
}
resource "aws_route_table" "t" {
 vpc_id = aws_vpc.v.id
}
resource "aws_route" "internet" {
 route_table_id = aws_route_table.t.id
 destination_cidr_block = "0.0.0.0/0"
 gateway_id = aws_internet_gateway.igw.id
}
resource "aws_route_table_association" "a" {
 subnet_id = aws_subnet.s.id
 route_table_id = aws_route_table.t.id
}
