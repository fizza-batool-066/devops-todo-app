resource "aws_vpc" "main" {
  cidr_block           = "10.0.0.0/16"
  enable_dns_hostnames = true
  tags                 = { Name = var.project }
}

resource "aws_internet_gateway" "main" {
  vpc_id = aws_vpc.main.id
}

resource "aws_subnet" "public" {
  vpc_id                  = aws_vpc.main.id
  cidr_block              = "10.0.1.0/24"
  availability_zone       = data.aws_availability_zones.available.names[0]
  map_public_ip_on_launch = true
}

resource "aws_route_table" "public" {
  vpc_id = aws_vpc.main.id
  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.main.id
  }
}

resource "aws_route_table_association" "public" {
  subnet_id      = aws_subnet.public.id
  route_table_id = aws_route_table.public.id
}

resource "aws_security_group" "servers" {
  name        = "${var.project}-servers"
  description = "Project servers"
  vpc_id      = aws_vpc.main.id
}

resource "aws_vpc_security_group_egress_rule" "all" {
  security_group_id = aws_security_group.servers.id
  ip_protocol       = "-1"
  cidr_ipv4         = "0.0.0.0/0"
}

# The three servers talk to each other freely.
resource "aws_vpc_security_group_ingress_rule" "internal" {
  security_group_id            = aws_security_group.servers.id
  referenced_security_group_id = aws_security_group.servers.id
  ip_protocol                  = "-1"
}

# Everything else is open to your address only.
resource "aws_vpc_security_group_ingress_rule" "from_me" {
  for_each = {
    ssh          = 22
    http_ingress = 80
    grafana      = 3000
    jenkins_app  = 8080 # Jenkins on ci, the Compose app on app
    sonarqube    = 9000
    prometheus   = 9090
    alertmanager = 9093
    app_k8s      = 30080
  }
  security_group_id = aws_security_group.servers.id
  description       = each.key
  from_port         = each.value
  to_port           = each.value
  ip_protocol       = "tcp"
  cidr_ipv4         = "${var.my_ip}/32"
}
